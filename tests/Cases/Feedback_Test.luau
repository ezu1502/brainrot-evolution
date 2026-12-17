-- Tests for the FEEDBACK totem (Phase 10, step 4): the rules
-- (Shared.rules.Feedback), the data (version 19), the server
-- (Server.features.Feedback) with a pretend store, the test tool, and the
-- window (client state/FeedbackView, ui/FeedbackPanel).
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local shared = game:GetService("ReplicatedStorage").Shared
	local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
	local FeedbackFeature = require(server.features.Feedback)
	local TestTools = require(server.features.TestTools)
	local Schema = require(server.platform.PlayerData.Schema)
	local Balance = require(shared.config.Balance)
	local Contract = require(shared.net.Contract)
	local Labels = require(shared.content.Labels)
	local Feedback = require(shared.rules.Feedback)
	local Stats = require(shared.rules.Stats)
	local FeedbackView = require(client.state.FeedbackView)
	local expect = t.expect

	local rules = Feedback.default
	local DAY = 86400
	local NOW = 20000 * DAY + 3600
	local GOOD = "The boss of Stage 12 hits too hard, please show the recommended Power."

	-- Rules ---------------------------------------------------------------------------

	t.test("Balance's feedback is valid; a message needs some size and words", function()
		expect.equal(Feedback.validate(Balance.feedback), nil)
		expect.equal(rules.problem(GOOD), nil)
		expect.equal(rules.problem("too short"), "short")
		expect.equal(rules.problem(string.rep("a", Balance.feedback.minLength + 5)), "words")
		expect.equal(rules.problem(string.rep("word ", Balance.feedback.maxLength)), "long")
		expect.equal(rules.problem("                         "), "short")
		expect.equal(rules.clean("  hello    there \n\n\n  friend  "), "hello there\nfriend")
		expect.truthy(Feedback.validate({ minLength = 5, maxLength = 2, minWords = 1, reward = Balance.feedback.reward }) ~= nil)
		expect.truthy(Feedback.validate({ minLength = 1, maxLength = 2, minWords = 1, reward = {} }) ~= nil)
	end)

	t.test("one a UTC day; the wait runs to the next midnight", function()
		local today = rules.dayOf(NOW)
		expect.truthy(rules.canSend(-1, today))
		expect.truthy(rules.canSend(today - 1, today))
		expect.falsy(rules.canSend(today, today))
		expect.equal(rules.nextIn(NOW), DAY - 3600)
	end)

	t.test("version 18 data migrates to 19: nothing sent yet", function()
		local old = Schema.default(1)
		old.feedback = nil
		local data = Schema.migrations[18](old)
		expect.equal(data.feedback.last, -1)
		expect.equal(Schema.validate(data), nil)
		data.feedback.last = 1.5
		expect.truthy(Schema.validate(data) ~= nil)
	end)

	t.test("the remote takes one text of a sane size", function()
		local validate = Contract.toServer.SendFeedback.validate
		expect.truthy(validate(GOOD))
		expect.falsy(validate(""))
		expect.falsy(validate(string.rep("a", 5000)))
		expect.falsy(validate(5))
		expect.falsy(validate(GOOD, GOOD))
	end)

	-- Server --------------------------------------------------------------------------

	local PLAYER = { Name = "Writer", UserId = 5 }

	local function setup(options)
		options = options or {}
		local env = { data = Schema.default(1), sent = {}, handlers = {}, stored = {}, sections = {}, now = NOW, canStore = options.canStore ~= false }
		local function copy(value)
			if type(value) ~= "table" then
				return value
			end
			local result = {}
			for k, v in value do
				result[k] = copy(v)
			end
			return result
		end
		env.feature = FeedbackFeature.new({
			net = {
				on = function(name, handler)
					env.handlers[name] = handler
				end,
				send = function(name, player, payload)
					table.insert(env.sent, { name = name, player = player, payload = payload })
				end,
			},
			playerData = {
				get = function()
					return env.data
				end,
				update = function(_player, mutator, sections)
					table.insert(env.sections, table.concat(sections or {}, ","))
					local draft = copy(env.data)
					local ok = pcall(mutator, draft)
					if ok then
						env.data = draft
					end
					return ok
				end,
			},
			store = {
				save = function(player, day, text)
					if not env.canStore then
						return false
					end
					table.insert(env.stored, { userId = player.UserId, day = day, text = text })
					return true
				end,
			},
			now = function()
				return env.now
			end,
		})
		env.feature.init()
		return env
	end

	local function statuses(env)
		local list = {}
		for _, message in env.sent do
			if message.name == "FeedbackResult" then
				table.insert(list, message.payload.status)
			end
		end
		return table.concat(list, ",")
	end

	t.test("a message is stored, then the day is marked and the potion given", function()
		local env = setup()
		env.handlers.SendFeedback(PLAYER, "  " .. GOOD .. "  ")
		expect.equal(#env.stored, 1)
		expect.equal(env.stored[1].text, GOOD) -- cleaned
		expect.equal(env.stored[1].day, rules.dayOf(NOW))
		expect.equal(Stats.feedbackLastOf(env.data), rules.dayOf(NOW))
		local potion = Balance.feedback.reward.potions[1]
		expect.equal(Stats.potionSecondsOf(env.data, potion.kind), potion.seconds)
		expect.equal(env.sections[1], "feedback,stats,potions")
		expect.equal(statuses(env), "ok")
		expect.equal(env.sent[#env.sent].name, "PotionGranted")
		expect.equal(Schema.validate(env.data), nil)
		-- Once a day.
		expect.equal(env.feature.send(PLAYER :: any, GOOD), "today")
		expect.equal(#env.stored, 1)
		-- The next UTC day: again.
		env.now += DAY
		expect.equal(env.feature.send(PLAYER :: any, GOOD), "ok")
		expect.equal(#env.stored, 2)
	end)

	t.test("too short, too long, too few words or junk: nothing stored, nothing given", function()
		local env = setup()
		expect.equal(env.feature.send(PLAYER :: any, "meh"), "short")
		expect.equal(env.feature.send(PLAYER :: any, string.rep("x", 40)), "words")
		expect.equal(env.feature.send(PLAYER :: any, string.rep("word ", 200)), "long")
		expect.equal(env.feature.send(PLAYER :: any, 42 :: any), "error")
		expect.equal(#env.stored, 0)
		expect.equal(Stats.feedbackLastOf(env.data), -1)
		expect.equal(statuses(env), "short,words,long")
	end)

	t.test("a message that cannot be stored gives nothing and may be sent again", function()
		local env = setup({ canStore = false })
		expect.equal(env.feature.send(PLAYER :: any, GOOD), "error")
		expect.equal(Stats.feedbackLastOf(env.data), -1)
		expect.equal(#env.sections, 0)
		env.canStore = true
		expect.equal(env.feature.send(PLAYER :: any, GOOD), "ok")
	end)

	t.test("TestFeedback reset lets the player send again (test experience only)", function()
		local data = Schema.default(1)
		Stats.setFeedbackLast(data, 123)
		local frozen = false
		local function tools(allowed)
			return TestTools.new({
				playerData = {
					update = function(_player, mutator)
						mutator(data)
						return true
					end,
					freeze = function()
						frozen = true
						return true
					end,
				},
				entitlements = {
					has = function()
						return allowed
					end,
				},
				onPlayer = function() end,
				log = function() end,
			})
		end
		expect.falsy(tools(false).resetFeedback({} :: any, "reset"))
		expect.equal(Stats.feedbackLastOf(data), 123)
		expect.falsy(tools(true).resetFeedback({} :: any, "nope"))
		expect.truthy(tools(true).resetFeedback({} :: any, "reset"))
		expect.truthy(frozen)
		expect.equal(Stats.feedbackLastOf(data), -1)
	end)

	-- Window ----------------------------------------------------------------------------

	t.test("the window: SEND only with a good text; the thanks and the wait once sent", function()
		local data = Schema.default(1)
		local screen = FeedbackView.screen(data, NOW, "short", nil)
		expect.falsy(screen.sent)
		expect.falsy(screen.canSend)
		expect.equal(screen.count, string.format(Labels.feedback.count, 5, Balance.feedback.maxLength))
		expect.truthy(FeedbackView.screen(data, NOW, GOOD, nil).canSend)
		expect.falsy(FeedbackView.screen(data, NOW, GOOD, "sending").canSend)
		expect.equal(FeedbackView.screen(data, NOW, GOOD, "error").status, Labels.feedback.status.error)
		local FeedbackPanel = require(client.ui.FeedbackPanel)
		local window = FeedbackPanel.build()
		FeedbackPanel.type(GOOD)
		FeedbackPanel.render(FeedbackView.screen(data, NOW, FeedbackPanel.text(), nil))
		local texts = FeedbackPanel.texts()
		expect.equal(texts.state, "form")
		expect.equal(texts.send, `{Labels.feedback.send}=on`)
		local sentTo = {}
		FeedbackPanel.on("send", function(text)
			table.insert(sentTo, text)
		end)
		FeedbackPanel.press("send", FeedbackPanel.text())
		expect.equal(sentTo[1], GOOD)
		-- Sent today.
		Stats.setFeedbackLast(data, rules.dayOf(NOW))
		FeedbackPanel.render(FeedbackView.screen(data, NOW, "", "ok"))
		texts = FeedbackPanel.texts()
		expect.equal(texts.state, "sent")
		expect.equal(texts.send, "")
		expect.equal(texts.wait, string.format(Labels.feedback.again, "23:00:00"))
		window:Destroy()
	end)
end

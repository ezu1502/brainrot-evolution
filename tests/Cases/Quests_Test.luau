-- Tests for quests (Phase 8): the rules (Shared.rules.Quests) and the
-- server (Server.features.Questing) with a pretend world and clock.
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local shared = game:GetService("ReplicatedStorage").Shared
	local Questing = require(server.features.Questing)
	local Schema = require(server.platform.PlayerData.Schema)
	local BigNum = require(shared.core.BigNum)
	local Balance = require(shared.config.Balance)
	local Quests = require(shared.rules.Quests)
	local Rewards = require(shared.rules.Rewards)
	local Stats = require(shared.rules.Stats)
	local expect = t.expect

	local rules = Quests.default
	local DAY = 86400
	local TODAY = 20000

	-- Rules ------------------------------------------------------------------------

	t.test("Balance's quests are valid: 4 daily and 10 weekly drawn from bigger pools", function()
		expect.equal(Quests.validate(Balance.quests), nil)
		expect.equal(#rules.dailyFor(TODAY), Balance.quests.dailyCount)
		expect.equal(#rules.weeklyFor(rules.weekOf(TODAY)), Balance.quests.weeklyCount)
		expect.truthy(#Balance.quests.daily > Balance.quests.dailyCount)
		expect.truthy(#Balance.quests.weekly > Balance.quests.weeklyCount)
		local bad = table.clone(Balance.quests)
		bad.dailyCount = #Balance.quests.daily + 1
		expect.truthy(Quests.validate(bad) ~= nil)
	end)

	t.test("the same day draws the same quests for everyone; another day may differ", function()
		local fresh = Quests.new(Balance.quests) -- no cache shared
		local a, b = rules.dailyFor(TODAY), fresh.dailyFor(TODAY)
		for index = 1, #a do
			expect.equal(a[index].id, b[index].id)
		end
		local seen = {}
		for _, quest in a do
			expect.falsy(seen[quest.id]) -- no quest twice in a day
			seen[quest.id] = true
		end
		local differs = false
		for day = TODAY + 1, TODAY + 10 do
			if rules.dailyFor(day)[1].id ~= a[1].id then
				differs = true
			end
		end
		expect.truthy(differs)
	end)

	t.test("weeks start on Mondays (UTC)", function()
		-- 1970-01-05 (day 4) was a Monday; the next Monday is day 11.
		expect.equal(rules.weekOf(4), rules.weekOf(10))
		expect.equal(rules.weekOf(11), rules.weekOf(4) + 1)
	end)

	t.test("history: the next few not claimed, read from the data", function()
		local data = Schema.default(1)
		local open = rules.openHistory(data)
		expect.equal(#open, Balance.quests.historyShown)
		expect.equal(open[1].id, Balance.quests.history[1].id)
		data.quests.history[open[1].id] = true
		expect.equal(rules.openHistory(data)[1].id, Balance.quests.history[2].id)
		Stats.setRebirths(data, 3)
		expect.equal(rules.statOf(data, "rebirths"), 3)
		Stats.addPet(data, Balance.pets.species[1].id, 0)
		expect.equal(rules.statOf(data, "pets"), 1)
	end)

	t.test("the game's messages count what happened", function()
		expect.equal(select(1, Questing.countsOf("StageCleared", { stage = 3 })), "stages")
		local counter, amount = Questing.countsOf("EnemiesHit", { hits = { { id = 1, health = 0 }, { id = 2, health = 5 }, { id = 3, health = 0 } } })
		expect.equal(counter, "enemies")
		expect.equal(amount, 2)
		counter, amount = Questing.countsOf("PetHatched", { pets = { {}, {}, {} } })
		expect.equal(counter, "eggs")
		expect.equal(amount, 3)
		expect.equal(select(1, Questing.countsOf("RewardClaimed", { source = "every5" })), "playtime")
		expect.equal(select(1, Questing.countsOf("RewardClaimed", { source = "login" })), nil)
		expect.equal(select(1, Questing.countsOf("RewardClaimed", { source = "quest" })), nil)
		expect.equal(select(1, Questing.countsOf("PlayerHit", { damage = 5 })), nil)
	end)

	-- Server --------------------------------------------------------------------------

	local PLAYER = { Name = "Tester" }

	local function setup()
		local env = {
			data = Schema.default(1),
			sent = {},
			sections = {},
			beats = {},
			handlers = {},
			now = TODAY * DAY + 3600,
		}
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
		env.feature = Questing.new({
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
					if not ok then
						return false
					end
					env.data = draft
					return true
				end,
			},
			now = function()
				return env.now
			end,
			onHeartbeat = function(callback)
				table.insert(env.beats, callback)
			end,
			onPlayerLeft = function(callback)
				env.left = callback
			end,
		})
		env.heartbeat = function(dt)
			for _, beat in env.beats do
				beat(dt)
			end
		end
		env.feature.init()
		return env
	end

	local function todaysQuest()
		return rules.dailyFor(Rewards.default.dayOf(TODAY * DAY + 3600))[1]
	end

	t.test("counts are saved together every few seconds, only for today's quests", function()
		local env = setup()
		local quest = todaysQuest()
		env.feature.count(PLAYER :: any, quest.counter, 1)
		env.feature.count(PLAYER :: any, quest.counter, 2)
		expect.equal(#env.sections, 0) -- not yet
		env.heartbeat(Balance.quests.flushEvery)
		expect.equal(#env.sections, 1)
		expect.equal(env.sections[1], "quests")
		expect.equal(env.data.quests.daily[quest.id], math.min(3, quest.goal))
		expect.equal(env.data.quests.day, TODAY)
		env.feature.count(PLAYER :: any, "nope", 5) -- not a counter
		env.heartbeat(Balance.quests.flushEvery)
		expect.equal(#env.sections, 1)
		expect.equal(Schema.validate(env.data), nil)
	end)

	t.test("a quest done is claimed once for its reward; a new day starts over", function()
		local env = setup()
		local quest = todaysQuest()
		expect.falsy(env.feature.claim(PLAYER :: any, quest.id)) -- not done
		env.feature.count(PLAYER :: any, quest.counter, quest.goal + 10)
		expect.truthy(env.feature.claim(PLAYER :: any, quest.id)) -- the pending count goes in first
		expect.equal(env.data.quests.daily[quest.id], quest.goal) -- capped
		expect.truthy(env.data.quests.dailyClaimed[quest.id])
		expect.truthy(BigNum.eq(Stats.trophiesOf(env.data), Rewards.default.trophiesOf(quest.reward, 0)))
		expect.falsy(env.feature.claim(PLAYER :: any, quest.id)) -- once
		local told = env.sent[1]
		expect.equal(told.name, "RewardClaimed")
		expect.equal(told.payload.source, "quest")
		env.now += DAY
		env.feature.count(PLAYER :: any, "enemies", 1)
		env.heartbeat(Balance.quests.flushEvery)
		expect.equal(env.data.quests.day, TODAY + 1)
		expect.equal(env.data.quests.dailyClaimed[quest.id], nil)
	end)

	t.test("history: open, done by the data and claimed in order", function()
		local env = setup()
		local first = Balance.quests.history[1]
		local later = Balance.quests.history[#Balance.quests.history]
		expect.falsy(env.feature.claim(PLAYER :: any, first.id)) -- not done
		env.data.stats[first.stat == "rebirths" and "rebirths" or "highestStageCleared"] = first.goal
		expect.truthy(env.feature.claim(PLAYER :: any, first.id))
		expect.truthy(env.data.quests.history[first.id])
		expect.falsy(env.feature.claim(PLAYER :: any, first.id))
		Stats.setHighestStageCleared(env.data, 100)
		expect.falsy(env.feature.claim(PLAYER :: any, later.id)) -- done, but not open yet
		expect.falsy(env.feature.claim(PLAYER :: any, "nope"))
	end)

	t.test("the remotes go to the feature; leaving keeps the last counts", function()
		local env = setup()
		local quest = todaysQuest()
		env.feature.count(PLAYER :: any, quest.counter, quest.goal)
		env.left(PLAYER)
		expect.equal(env.data.quests.daily[quest.id], quest.goal)
		env.handlers.ClaimQuest(PLAYER, quest.id)
		expect.truthy(env.data.quests.dailyClaimed[quest.id])
	end)

	t.test("version 13 data migrates to version 14: no quests done yet", function()
		local v13 = Schema.default(1)
		v13.quests = nil
		local data = Schema.migrations[13](v13)
		expect.equal(Schema.validate(data), nil)
		expect.equal(data.quests.day, -1)
		expect.throws(function()
			Schema.migrations[13](Schema.default(1))
		end)
		local wrong = Schema.default(1)
		wrong.quests.daily.x = -1
		expect.equal(Schema.validate(wrong), "quests is invalid")
	end)
end

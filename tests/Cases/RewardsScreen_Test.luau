-- Tests for the REWARDS panel (Phase 8, step 4): what it shows (client
-- state/RewardsView), the panel built off screen and the HUD's red count.
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local shared = game:GetService("ReplicatedStorage").Shared
	local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
	local Schema = require(server.platform.PlayerData.Schema)
	local Labels = require(shared.content.Labels)
	local Rewards = require(shared.rules.Rewards)
	local Stats = require(shared.rules.Stats)
	local RewardsView = require(client.state.RewardsView)
	local expect = t.expect

	local rules = Rewards.default
	local DAY = 86400
	local NOW = 20000 * DAY + 3600

	t.test("the login cards: today's to claim, the streak's done, the rest ahead", function()
		local data = Schema.default(1)
		local screen = RewardsView.screen(data, "ready", NOW, 0, false)
		expect.equal(#screen.days, rules.loginDays())
		expect.equal(screen.day, 1)
		expect.equal(screen.days[1].state, "today")
		expect.equal(screen.days[2].state, "future")
		expect.truthy(screen.canClaimLogin)
		expect.equal(screen.nextIn, DAY - 3600)
		-- Claimed day 1 yesterday and day 2 today.
		rules.claimLogin(data.rewards, rules.dayOf(NOW) - 1)
		rules.claimLogin(data.rewards, rules.dayOf(NOW))
		screen = RewardsView.screen(data, "ready", NOW, 0, false)
		expect.equal(screen.days[1].state, "claimed")
		expect.equal(screen.days[2].state, "claimedToday")
		expect.falsy(screen.canClaimLogin)
		expect.equal(screen.waiting, 0)
	end)

	t.test("the timers run on between the server's counts, slower when AFK; a ready one says READY", function()
		local data = Schema.default(1)
		local first = rules.timers()[1]
		data.rewards.timers[first.id] = 100
		local screen = RewardsView.screen(data, "ready", NOW, 10, false)
		expect.equal(screen.timers[1].have, 110)
		expect.equal(screen.timers[1].time, string.format(Labels.rewards.progress, "1:50", RewardsView.clock(first.every)))
		expect.equal(RewardsView.screen(data, "ready", NOW, 10, true).timers[1].have, 100 + 10 * rules.afkSpeed())
		data.rewards.timers[first.id] = first.every
		screen = RewardsView.screen(data, "ready", NOW, 10, false)
		expect.truthy(screen.timers[1].ready)
		expect.equal(screen.timers[1].time, Labels.rewards.ready)
		expect.equal(screen.waiting, 2) -- the login and this timer
	end)

	t.test("a lost streak offers Restore with its price, or a kept credit (Phase 9)", function()
		local data = Schema.default(1)
		local today = rules.dayOf(NOW)
		expect.equal(RewardsView.screen(data, "ready", NOW, 0, false).restore, nil)
		data.rewards.login = { next = 4, last = today - 3 }
		local screen = RewardsView.screen(data, "ready", NOW, 0, false)
		expect.equal((screen.restore :: any).day, 4)
		expect.equal((screen.restore :: any).credits, 0)
		local RewardsPanel = require(client.ui.RewardsPanel)
		local Store = require(client.platform.Store)
		local window = RewardsPanel.build()
		RewardsPanel.render(screen)
		expect.equal(RewardsPanel.texts().restore, `{string.format(Labels.rewards.restore, 4)} {Store.priceText("restoreStreak")}`)
		Stats.addCredit(data, "restoreStreak")
		RewardsPanel.render(RewardsView.screen(data, "ready", NOW, 0, false))
		expect.equal(RewardsPanel.texts().restore, `{string.format(Labels.rewards.restore, 4)} {string.format(Labels.store.use, 1)}`)
		window:Destroy()
	end)

	t.test("a reward reads as Trophies from the best Stage and its potions", function()
		local text = RewardsView.rewardText({ trophies = 2, potions = { { kind = "luck", seconds = 300 } } }, 0)
		local trophies = string.format(Labels.rewards.trophies, "20") -- 2 x Stage 1's Return Pad (10)
		expect.equal(text, trophies .. Labels.rewards.join .. string.format(Labels.rewards.potion, Labels.potions.names.luck, "5:00"))
		expect.equal(RewardsView.clock(3600), "1:00:00")
	end)

	t.test("the panel draws the cards and the timers and reports presses", function()
		local RewardsPanel = require(client.ui.RewardsPanel)
		local window = RewardsPanel.build()
		local data = Schema.default(1)
		Stats.setHighestStageCleared(data, 0)
		RewardsPanel.render(RewardsView.screen(data, "ready", NOW, 0, true))
		local texts = RewardsPanel.texts()
		expect.truthy(string.find(texts.days, "=CLAIM", 1, true) ~= nil)
		expect.equal(texts.loginInfo, string.format(Labels.rewards.loginInfo, 1, rules.loginDays(), RewardsView.clock(DAY - 3600)))
		expect.equal(texts.playtimeInfo, string.format(Labels.rewards.afk, math.round(rules.afkSpeed() * 100)))
		local claimed = {}
		RewardsPanel.on("claimTimer", function(id)
			table.insert(claimed, id)
		end)
		RewardsPanel.press("claimTimer", "every5")
		expect.equal(claimed[1], "every5")
		window:Destroy()
	end)

	t.test("the HUD shows a red count on a button, hidden at 0", function()
		local Hud = require(client.ui.Hud)
		local gui = Hud.build()
		Hud.setAlert("rewards", 2)
		expect.equal(Hud.alertOf("rewards"), "2")
		Hud.setAlert("rewards", 0)
		expect.equal(Hud.alertOf("rewards"), nil)
		gui:Destroy()
	end)
end

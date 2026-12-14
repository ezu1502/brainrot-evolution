-- Tests for the QUESTS panel (Phase 8, step 6): what it shows (client
-- state/QuestsView) and the panel built off screen.
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local shared = game:GetService("ReplicatedStorage").Shared
	local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
	local Schema = require(server.platform.PlayerData.Schema)
	local Balance = require(shared.config.Balance)
	local Labels = require(shared.content.Labels)
	local Quests = require(shared.rules.Quests)
	local QuestsView = require(client.state.QuestsView)
	local expect = t.expect

	local rules = Quests.default
	local DAY = 86400
	local TODAY = 20000
	local NOW = TODAY * DAY + 3600

	t.test("every counter and stat has a text and an icon", function()
		local Theme = require(client.ui.Theme)
		for counter in Quests.COUNTERS do
			expect.truthy((Labels.quests.counters :: any)[counter] ~= nil)
			expect.truthy((Theme.quests.icons :: any)[counter] ~= nil)
		end
		for stat in Quests.STATS do
			expect.truthy((Labels.quests.stats :: any)[stat] ~= nil)
			expect.truthy((Theme.quests.icons :: any)[stat] ~= nil)
		end
	end)

	t.test("today's quests: progress if it is today's, CLAIM when done, CLAIMED after", function()
		local data = Schema.default(1)
		local screen = QuestsView.screen(data, "ready", NOW, "daily")
		expect.equal(#screen.rows, Balance.quests.dailyCount)
		expect.equal(screen.rows[1].have, 0)
		expect.equal(screen.info, string.format(Labels.quests.renewDaily, "23:00:00"))
		local quest = rules.dailyFor(TODAY)[1]
		rules.renew(data.quests, TODAY, rules.weekOf(TODAY))
		data.quests.daily[quest.id] = quest.goal
		screen = QuestsView.screen(data, "ready", NOW, "daily")
		expect.equal(screen.rows[1].state, "claim")
		expect.equal(screen.daily.done, 1)
		expect.equal(screen.waiting, 1) -- a new profile has no history milestone done
	end)

	t.test("history shows the next few; one done by the data can be claimed", function()
		local data = Schema.default(1)
		local screen = QuestsView.screen(data, "ready", NOW, "history")
		expect.equal(#screen.rows, Balance.quests.historyShown)
		expect.equal(screen.info, Labels.quests.historyInfo)
		local first = Balance.quests.history[1]
		expect.equal(screen.rows[1].state, if rules.statOf(data, first.stat) >= first.goal then "claim" else "progress")
	end)

	t.test("the panel draws the rows and reports presses", function()
		local QuestsPanel = require(client.ui.QuestsPanel)
		local window = QuestsPanel.build()
		local data = Schema.default(1)
		QuestsPanel.render(QuestsView.screen(data, "ready", NOW, "weekly"))
		local texts = QuestsPanel.texts()
		expect.equal(texts.weekly, string.format(Labels.quests.weekly, 0, Balance.quests.weeklyCount))
		local _, rows = string.gsub(texts.rows, "=button", "")
		expect.equal(rows, Balance.quests.weeklyCount)
		local claimed = {}
		QuestsPanel.on("claim", function(id)
			table.insert(claimed, id)
		end)
		QuestsPanel.press("claim", "x")
		expect.equal(claimed[1], "x")
		window:Destroy()
	end)
end

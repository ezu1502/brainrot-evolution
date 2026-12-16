--!strict
--[[
	The daily login and the playtime rewards on the client (Phase 8). The
	server decides; this only asks and shows:
	  * the HUD's Rewards button opens the REWARDS panel (board 23); CLAIM
	    asks ClaimLogin or ClaimPlaytime;
	  * the red count on the Rewards button: rewards waiting for CLAIM;
	  * "+N Trophies" when a reward is claimed (its potions show their own
	    notice, after it).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local NumberFormat = require(ReplicatedStorage.Shared.core.NumberFormat)
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Net = require(script.Parent.Parent.platform.Net)
local ShownState = require(script.Parent.Parent.state.ShownState)
local RewardsView = require(script.Parent.Parent.state.RewardsView)
local Hud = require(script.Parent.Parent.ui.Hud)
local RewardsPanel = require(script.Parent.Parent.ui.RewardsPanel)
local PotionHud = require(script.Parent.Parent.ui.PotionHud)
local Store = require(script.Parent.Parent.platform.Store)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)

local REDRAW_EVERY = 0.5

local Rewarding = {}

-- The last rewards section from the server and when it came.
local lastRewards: any = nil
local receivedAt = os.clock()

local function isAfk(): boolean
	return (Players.LocalPlayer :: Player):GetAttribute("Afk") == true
end

local function refresh()
	local shown = ShownState.current()
	if not shown or not shown.data or shown.data.rewards == nil then
		return
	end
	local data = shown.data
	local now = os.time()
	Hud.setAlert("rewards", RewardsView.waiting(data, now))
	if RewardsPanel.isOpen() then
		RewardsPanel.render(RewardsView.screen(data, shown.status, now, os.clock() - receivedAt, isAfk()))
	end
end

function Rewarding.init()
	RewardsPanel.on("claimLogin", function()
		Net.send("ClaimLogin")
	end)
	RewardsPanel.on("claimTimer", function(id: string)
		Net.send("ClaimPlaytime", id)
	end)
	-- Restore Streak (Robux, Phase 9): a kept credit first, else buy one.
	RewardsPanel.on("restore", function()
		local shown = ShownState.current()
		local data = shown and shown.data
		if data and Stats.creditsOf(data, "restoreStreak") > 0 then
			Net.send("UseCredit", "restoreStreak")
		else
			Store.buy("restoreStreak")
		end
	end)
	Net.on("RewardClaimed", function(payload: any)
		local trophies = if type(payload) == "table" then payload.trophies else nil
		if type(trophies) == "table" and type(trophies.m) == "number" and type(trophies.e) == "number" then
			local amount = BigNum.new(trophies.m, trophies.e)
			if not BigNum.isZero(amount) then
				PotionHud.notice(string.format(Labels.rewards.gained, NumberFormat.short(amount)))
			end
		end
	end)
	ShownState.subscribe(function(shown)
		local rewards = shown.data and shown.data.rewards
		if rewards ~= lastRewards then
			lastRewards = rewards
			receivedAt = os.clock()
			refresh()
		end
	end)
end

function Rewarding.start()
	local button = Hud.button("rewards")
	assert(button, "the HUD has no Rewards button")
	button.Activated:Connect(function()
		local shown = ShownState.current()
		if shown and shown.data then
			RewardsPanel.open()
			refresh()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(REDRAW_EVERY)
			refresh()
		end
	end)
end

return table.freeze(Rewarding)

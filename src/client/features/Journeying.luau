--!strict
--[[
	The run through the Stages on the client: only shows what the server says.

	  JourneyState      the run started, a Stage was cleared or the run ended:
	                    Rebirth is locked and TELEPORT hidden while it lasts
	                    (the server refuses both then too); the exits and the
	                    Return Pads follow it (world/RouteVisuals).
	  StageCleared      "STAGE 3 CLEAR!" with what its Return Pad pays and the
	                    Stage it opened; the Stage panel says CLEAR.
	  TrophiesCollected "+26 TROPHIES" with the Stage and the pad's multiplier
	                    (the counter itself follows the data).
	  BossDefeated      "BOSS DEFEATED!", the Trophies paid at once and what
	                    the Stage's Return Pad pays; it stands for the Stage
	                    clear banner too.
]]

local Net = require(script.Parent.Parent.platform.Net)
local Hud = require(script.Parent.Parent.ui.Hud)
local CombatHud = require(script.Parent.Parent.ui.CombatHud)
local Banner = require(script.Parent.Parent.ui.Banner)
local RebirthPanel = require(script.Parent.Parent.ui.RebirthPanel)
local TeleportPanel = require(script.Parent.Parent.ui.TeleportPanel)
local RouteVisuals = require(script.Parent.Parent.world.RouteVisuals)
local Stages = require(game:GetService("ReplicatedStorage").Shared.rules.Stages)
local Stats = require(game:GetService("ReplicatedStorage").Shared.rules.Stats)
local ShownState = require(script.Parent.Parent.state.ShownState)

-- The Trophy Bonus now: the Upgrade x a Trophy potion (1 until the data
-- arrives).
local function trophyBonus(): number
	local shown = ShownState.current()
	local data = shown and shown.data
	return if data then Stats.trophyBonusOf(data) else 1
end

local Journeying = {}

-- What a run locks and hides (decided 2026-12-08 and 2026-12-10).
local LOCKED_DURING_RUN = { "rebirth" }
local HIDDEN_DURING_RUN = { "teleport" }

local function isBigNum(value: unknown): boolean
	return type(value) == "table" and type((value :: any).m) == "number" and type((value :: any).e) == "number"
end

local function onJourneyState(state: any)
	if type(state) ~= "table" then
		return
	end
	local active = state.active == true
	local cleared: { [number]: boolean } = {}
	if type(state.cleared) == "table" then
		for _, stage in state.cleared do
			if type(stage) == "number" then
				cleared[stage] = true
			end
		end
	end
	for _, id in LOCKED_DURING_RUN do
		Hud.setLocked(id, active)
	end
	for _, id in HIDDEN_DURING_RUN do
		Hud.setVisible(id, not active)
	end
	if active then
		RebirthPanel.close()
		TeleportPanel.close()
	end
	RouteVisuals.set(active, cleared)
end

local function onStageCleared(payload: any)
	if type(payload) ~= "table" or type(payload.stage) ~= "number" or not isBigNum(payload.trophies) then
		return
	end
	local nextStage = if type(payload.nextStage) == "number" then payload.nextStage else nil
	CombatHud.markCleared(payload.stage)
	if Banner.showsBoss(payload.stage) then
		return -- the boss banner already says it
	end
	Banner.stageClear(payload.stage, payload.trophies, nextStage)
end

local function onTrophiesCollected(payload: any)
	if
		type(payload) ~= "table"
		or type(payload.stage) ~= "number"
		or not isBigNum(payload.amount)
		or type(payload.multiplier) ~= "number"
	then
		return
	end
	Banner.trophies(payload.amount, payload.stage, payload.multiplier)
end

local function onBossDefeated(payload: any)
	if type(payload) ~= "table" or type(payload.stage) ~= "number" or not isBigNum(payload.amount) then
		return
	end
	Banner.bossDefeated(payload.amount, payload.stage, Stats.withTrophyBonus(Stages.default.rewardOf(payload.stage, 1), trophyBonus()))
end

function Journeying.init()
	Net.on("JourneyState", onJourneyState)
	-- Return Pads show what they pay with the Trophy Bonus.
	ShownState.subscribe(function()
		RouteVisuals.setTrophyBonus(trophyBonus())
	end)
	Net.on("StageCleared", onStageCleared)
	Net.on("TrophiesCollected", onTrophiesCollected)
	Net.on("BossDefeated", onBossDefeated)
end

function Journeying.start()
	RouteVisuals.start()
end

return table.freeze(Journeying)

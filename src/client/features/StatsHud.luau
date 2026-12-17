--!strict
--[[
	Keeps the HUD's numbers up to date from ShownState: the Power and its
	Level bar (with the discreet mark when the shown Level goes up), the
	multiplier chip (Rebirth x Pad), the Trophies counter and, while on a
	Training Pad, the passive gain beside the Power ("+36/s"). Both count
	the friends here (Phase 10).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NumberFormat = require(ReplicatedStorage.Shared.core.NumberFormat)
local Progression = require(ReplicatedStorage.Shared.rules.Progression)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local ShownState = require(script.Parent.Parent.state.ShownState)
local PadView = require(script.Parent.Parent.state.PadView)
local FriendsHere = require(script.Parent.Parent.state.FriendsHere)
local LevelTracker = require(script.Parent.Parent.state.LevelTracker)
local Hud = require(script.Parent.Parent.ui.Hud)
local PowerHud = require(script.Parent.Parent.ui.PowerHud)

local StatsHud = {}

local levels = LevelTracker.new()

local function render(shown: ShownState.Shown)
	local power = shown.power
	PowerHud.set(power)
	if power then
		if levels.observe(Progression.default.levelOf(power)) then
			PowerHud.levelUp()
		end
	else
		levels.reset()
	end

	local data = shown.data
	if not data then
		return
	end
	local friends = FriendsHere.count()
	Hud.setText("multiplier", "x" .. NumberFormat.short(Stats.clickMultiplier(data, shown.pad, friends)))
	Hud.setText("trophies", NumberFormat.short(Stats.trophiesOf(data)))
	local pad = shown.pad
	PowerHud.setRate(if pad and shown.status == "ready" then PadView.rateText(data, pad, friends) else nil)
end

function StatsHud.init()
	ShownState.subscribe(render)
	FriendsHere.onChange(function()
		local shown = ShownState.current()
		if shown then
			render(shown)
		end
	end)
end

return table.freeze(StatsHud)

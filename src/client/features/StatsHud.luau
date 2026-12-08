--!strict
--[[
	Keeps the HUD's numbers about the click up to date: the multiplier chip
	(Rebirth x Pad) and, while on a Training Pad, the passive gain beside the
	Power ("+36/s"). Reads what is on screen from ShownState.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NumberFormat = require(ReplicatedStorage.Shared.core.NumberFormat)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local ShownState = require(script.Parent.Parent.state.ShownState)
local PadView = require(script.Parent.Parent.state.PadView)
local Hud = require(script.Parent.Parent.ui.Hud)
local PowerHud = require(script.Parent.Parent.ui.PowerHud)

local StatsHud = {}

local function render(shown: ShownState.Shown)
	local data = shown.data
	if not data then
		return
	end
	Hud.setText("multiplier", "x" .. NumberFormat.short(Stats.clickMultiplier(data, shown.pad)))
	local pad = shown.pad
	PowerHud.setRate(if pad and shown.status == "ready" then PadView.rateText(data, pad) else nil)
end

function StatsHud.init()
	ShownState.subscribe(render)
end

return table.freeze(StatsHud)

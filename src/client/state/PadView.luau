--!strict
--[[
	What a Training Pad shows to the local player, and the passive gain shown
	beside the Power. Pure: no Instances, so it is tested on its own.

	  PadView.of(index, rebirths) -> View?     nil for a pad not in the table
	  PadView.rateText(data, pad) -> "+36/s"   passive Power per second on it
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local NumberFormat = require(ReplicatedStorage.Shared.core.NumberFormat)
local Balance = require(ReplicatedStorage.Shared.config.Balance)
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Pads = require(ReplicatedStorage.Shared.rules.Pads)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)

export type View = {
	unlocked: boolean,
	multiplierText: string, -- "X3 POWER"
	rebirthsText: string, -- "2 Rebirths"
}

local PadView = {}

local function short(value: number): string
	return NumberFormat.short(BigNum.fromNumber(value))
end

function PadView.of(index: number, rebirths: number): View?
	local rules = Pads.default
	local required = rules.requiredRebirths(index)
	if required == nil then
		return nil
	end
	-- The pad's own multiplier, whether or not this player has unlocked it.
	local multiplier = rules.multiplierFor(index, required)
	return {
		unlocked = rules.isUnlocked(index, rebirths),
		multiplierText = string.format(Labels.pad.multiplier, NumberFormat.short(multiplier)),
		rebirthsText = string.format(Labels.pad.rebirths, short(required)),
	}
end

function PadView.rateText(data: any, pad: number): string
	local perSecond = BigNum.mul(Stats.clickGain(data, pad), BigNum.fromNumber(Balance.padPassive.perSecond))
	return string.format(Labels.pad.rate, NumberFormat.short(perSecond))
end

return table.freeze(PadView)

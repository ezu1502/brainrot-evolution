--!strict
--[[
	The player's stats, read from and written to the player data. This is the
	only module that knows where Power and the Rebirth count live in the data
	and how they are stored, and the only one that computes what a click is
	worth.

	Shared on purpose: the server applies a click with it and the client uses
	the very same rule to show the gain right away (client prediction).

	  Stats.powerOf(data)            the Power, as a BigNum
	  Stats.setPower(data, power)    stores a Power into (a draft of) the data
	  Stats.rebirthsOf(data)         Rebirths done so far
	  Stats.setRebirths(data, count) stores the Rebirth count
	  Stats.clickMultiplier(data)    everything a click is multiplied by
	                                 (today the Rebirth multiplier)
	  Stats.clickGain(data)          Power earned by one click:
	                                 base x clickMultiplier

	Multipliers of later phases (pads, pets...) join clickMultiplier; its
	callers do not change.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Balance = require(ReplicatedStorage.Shared.config.Balance)
local Rebirth = require(script.Parent.Rebirth)

type BigNum = BigNum.BigNum

local Stats = {}

local CLICK_POWER = Balance.click.power
assert(
	type(CLICK_POWER) == "number" and CLICK_POWER > 0 and CLICK_POWER < math.huge,
	"Balance.click.power must be a finite number > 0"
)
local BASE_CLICK_GAIN = BigNum.fromNumber(CLICK_POWER)

function Stats.powerOf(data: any): BigNum
	local power = BigNum.deserialize(data.stats.power)
	-- Stored data is validated on every load and save, so this means a bug.
	assert(power, "Stats.powerOf: stats.power is not a valid BigNum")
	return power
end

function Stats.setPower(data: any, power: BigNum)
	data.stats.power = BigNum.serialize(power)
end

function Stats.rebirthsOf(data: any): number
	local rebirths = data.stats.rebirths
	-- Stored data is validated on every load and save, so this means a bug.
	assert(type(rebirths) == "number" and rebirths >= 0 and rebirths % 1 == 0, "Stats.rebirthsOf: stats.rebirths is invalid")
	return rebirths
end

function Stats.setRebirths(data: any, rebirths: number)
	data.stats.rebirths = rebirths
end

function Stats.clickMultiplier(data: any): BigNum
	return Rebirth.default.multiplierOf(Stats.rebirthsOf(data))
end

function Stats.clickGain(data: any): BigNum
	return BigNum.mul(BASE_CLICK_GAIN, Stats.clickMultiplier(data))
end

return table.freeze(Stats)

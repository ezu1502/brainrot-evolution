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
	  Stats.clickMultiplier(data, pad?)  everything a click is multiplied by:
	                                 Rebirth x the Training Pad the player is
	                                 on (a locked pad counts as none)
	  Stats.clickGain(data, pad?)    Power earned by one click:
	                                 base x clickMultiplier
	  Stats.addClicks(data, count, pad?)  adds that many clicks to the Power:
	                                 the one way clicks of any source count

	The pad is not part of the data (it is where the player is standing), so it
	is passed in. Multipliers of later phases (pets...) join clickMultiplier.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Balance = require(ReplicatedStorage.Shared.config.Balance)
local Rebirth = require(script.Parent.Rebirth)
local Pads = require(script.Parent.Pads)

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

function Stats.clickMultiplier(data: any, pad: number?): BigNum
	local rebirths = Stats.rebirthsOf(data)
	return BigNum.mul(Rebirth.default.multiplierOf(rebirths), Pads.default.multiplierFor(pad, rebirths))
end

function Stats.clickGain(data: any, pad: number?): BigNum
	return BigNum.mul(BASE_CLICK_GAIN, Stats.clickMultiplier(data, pad))
end

-- Adds `count` clicks (by hand, automatic or passive) to (a draft of) the data.
function Stats.addClicks(data: any, count: number, pad: number?)
	local gain = BigNum.mul(Stats.clickGain(data, pad), BigNum.fromNumber(count))
	Stats.setPower(data, BigNum.add(Stats.powerOf(data), gain))
end

return table.freeze(Stats)

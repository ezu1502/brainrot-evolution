--!strict
--[[
	The player's stats, read from and written to the player data. This is the
	only module that knows where Power lives in the data and how it is stored,
	and the only one that computes what a click is worth.

	Shared on purpose: the server applies a click with it and the client uses
	the very same rule to show the gain right away (client prediction).

	  Stats.powerOf(data)          the Power, as a BigNum
	  Stats.setPower(data, power)  stores a Power into (a draft of) the data
	  Stats.clickGain(data)        Power earned by one click

	Multipliers of later phases (Rebirth, pads, pets...) join clickGain; its
	callers do not change.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Balance = require(ReplicatedStorage.Shared.config.Balance)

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

-- `data` is unused for now; it is where multipliers will come from.
function Stats.clickGain(_data: any): BigNum
	return BASE_CLICK_GAIN
end

return table.freeze(Stats)

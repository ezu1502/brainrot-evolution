--!strict
--[[
	The player's stats, read from and written to the player data. This is the
	only module that knows where Power, the Rebirth count, the Trophies and the
	Stage progress live in the data and how they are stored, and the only one
	that computes what a click is worth.

	Shared on purpose: the server applies a click with it and the client uses
	the very same rule to show the gain right away (client prediction).

	  Stats.powerOf(data)            the Power, as a BigNum
	  Stats.setPower(data, power)    stores a Power into (a draft of) the data
	  Stats.rebirthsOf(data)         Rebirths done so far
	  Stats.setRebirths(data, count) stores the Rebirth count
	  Stats.clickMultiplier(data, pad?)  everything a click is multiplied by:
	                                 Rebirth x the Training Pad the player is
	                                 on (a locked pad counts as none) x the
	                                 Global Multiplier Upgrade
	  Stats.clickGain(data, pad?)    Power earned by one click:
	                                 base x clickMultiplier
	  Stats.addClicks(data, count, pad?)  adds that many clicks to the Power:
	                                 the one way clicks of any source count
	  Stats.trophiesOf(data)         Trophies owned, as a BigNum
	  Stats.setTrophies(data, amount)
	  Stats.addTrophies(data, amount)  adds a BigNum of Trophies
	  Stats.highestStageClearedOf(data)  the highest Stage ever cleared (0: none)
	  Stats.setHighestStageCleared(data, stage)
	  Stats.upgradeLevelOf(data, id)   the level bought (0: none)
	  Stats.setUpgradeLevel(data, id, level)
	  Stats.upgradeValue(data, id)     that Upgrade's value now (Upgrades rules)

	What the Upgrades change (Phase 5), the one place both sides read:
	  Stats.damageFactorOf(data)       strike damage x this (Damage)
	  Stats.healthFactorOf(data)       max health x this (Max Health)
	  Stats.lightCooldownOf(data)      the light strike's wait (Attack Speed)
	  Stats.walkSpeedOf(data)          studs per second (Movement Speed)
	  Stats.trophyRewardOf(data, amount)  Trophies a reward really pays:
	                                   amount x Trophy Bonus, whole below 1e15
	  Stats.withTrophyBonus(amount, bonus)  the same from the bonus alone
	                                   (screens that only know the bonus)

	The pad is not part of the data (it is where the player is standing), so it
	is passed in. Multipliers of later phases (pets...) join clickMultiplier.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Balance = require(ReplicatedStorage.Shared.config.Balance)
local Rebirth = require(script.Parent.Rebirth)
local Pads = require(script.Parent.Pads)
local Upgrades = require(script.Parent.Upgrades)

type BigNum = BigNum.BigNum

local Stats = {}

-- The data sections Stats reads and writes. An update whose mutator only
-- uses Stats passes this, so only `stats` is copied, checked and resent.
Stats.SECTIONS = table.freeze({ "stats" })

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
	local multiplier = BigNum.mul(Rebirth.default.multiplierOf(rebirths), Pads.default.multiplierFor(pad, rebirths))
	return BigNum.mul(multiplier, BigNum.fromNumber(Stats.upgradeValue(data, "globalMultiplier")))
end

function Stats.clickGain(data: any, pad: number?): BigNum
	return BigNum.mul(BASE_CLICK_GAIN, Stats.clickMultiplier(data, pad))
end

-- Adds `count` clicks (by hand, automatic or passive) to (a draft of) the data.
function Stats.addClicks(data: any, count: number, pad: number?)
	local gain = BigNum.mul(Stats.clickGain(data, pad), BigNum.fromNumber(count))
	Stats.setPower(data, BigNum.add(Stats.powerOf(data), gain))
end

function Stats.trophiesOf(data: any): BigNum
	local trophies = BigNum.deserialize(data.stats.trophies)
	-- Stored data is validated on every load and save, so this means a bug.
	assert(trophies, "Stats.trophiesOf: stats.trophies is not a valid BigNum")
	return trophies
end

function Stats.setTrophies(data: any, trophies: BigNum)
	data.stats.trophies = BigNum.serialize(trophies)
end

function Stats.addTrophies(data: any, amount: BigNum)
	Stats.setTrophies(data, BigNum.add(Stats.trophiesOf(data), amount))
end

function Stats.highestStageClearedOf(data: any): number
	local stage = data.stats.highestStageCleared
	-- Stored data is validated on every load and save, so this means a bug.
	assert(
		type(stage) == "number" and stage >= 0 and stage % 1 == 0,
		"Stats.highestStageClearedOf: stats.highestStageCleared is invalid"
	)
	return stage
end

function Stats.setHighestStageCleared(data: any, stage: number)
	data.stats.highestStageCleared = stage
end

function Stats.upgradeLevelOf(data: any, id: string): number
	local upgrades = data.stats.upgrades
	local level = if type(upgrades) == "table" then upgrades[id] else nil
	-- A level above the Upgrade's current maximum (Balance lowered it) counts
	-- as the maximum.
	local rules = Upgrades.default
	if type(level) ~= "number" then
		return 0
	end
	return if rules.has(id) then math.min(level, rules.maxLevel(id)) else level
end

function Stats.setUpgradeLevel(data: any, id: string, level: number)
	data.stats.upgrades[id] = level
end

function Stats.upgradeValue(data: any, id: string): number
	return Upgrades.default.valueAt(id, Stats.upgradeLevelOf(data, id))
end

function Stats.damageFactorOf(data: any): number
	return Stats.upgradeValue(data, "damage")
end

function Stats.healthFactorOf(data: any): number
	return Stats.upgradeValue(data, "maxHealth")
end

function Stats.lightCooldownOf(data: any): number
	return Stats.upgradeValue(data, "attackSpeed")
end

function Stats.walkSpeedOf(data: any): number
	return Stats.upgradeValue(data, "moveSpeed")
end

-- Below this, a reward is rounded to whole Trophies.
local WHOLE_TROPHIES = 1e15

function Stats.withTrophyBonus(amount: BigNum, bonus: number): BigNum
	local value = BigNum.mul(amount, BigNum.fromNumber(bonus))
	local plain = BigNum.toNumber(value)
	if plain < WHOLE_TROPHIES then
		return BigNum.fromNumber(math.floor(plain + 0.5 + 1e-9 * plain))
	end
	return value
end

function Stats.trophyRewardOf(data: any, amount: BigNum): BigNum
	return Stats.withTrophyBonus(amount, Stats.upgradeValue(data, "trophyBonus"))
end

return table.freeze(Stats)

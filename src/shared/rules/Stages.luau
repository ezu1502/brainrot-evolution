--!strict
--[[
	Stage rules: how hard each Stage is, what its horde looks like and what
	its Return Pads pay. Stages are numbered from 1; the code works for any
	number of them (the map decides how many exist).

	How a run works (decided 2026-12-08): defeating every enemy of Stage N
	only unlocks Stage N + 1 and that room's Return Pads. The Return Pad of
	Stage N pays Stage N's Trophies times the pad's multiplier and takes the
	player to the spawn. There are no pending Trophies: dying, fleeing or
	leaving loses no Trophies, it only ends the run.

	Difficulty is measured in Power (Balance.stages):
	  recommendedPower(N) = first x growth^(N - 1)   (100, 250, 625...)
	  enemyHealth(N)      = hitsToDefeat light strikes of a player with the
	                        recommended Power (damage multiplier 1)
	  enemyDamage(N)      = the max health of that player / hitsToDefeatPlayer
	  trophiesOf(N)       = first x growth^(N - 1), rounded to a whole number
	                        (10, 16, 26, 41...)

	  Stages.default                       from Balance.stages
	  Stages.new(config, health) / Stages.validate(config)

	  rules.recommendedPower(stage) -> BigNum
	  rules.enemyHealth(stage) -> BigNum
	  rules.enemyDamage(stage) -> BigNum
	  rules.trophiesOf(stage) -> BigNum
	  rules.rewardOf(stage, padMultiplier) -> BigNum   what a Return Pad pays
	  rules.bossReward(stage) -> BigNum    what defeating its boss pays at once:
	                                       bossReward x the base pad reward,
	                                       rounded down (687 -> 343)
	  rules.hordeSize(random) -> number    a horde size, min..max
	  rules.enemyKind(random) -> "melee" | "shooter"   (enemies.shooterShare)
	  rules.bossOf(stage) -> Boss?         nil for a Stage without a boss
	  rules.highestAfterClear(highest, stage) -> number
	        the highest Stage cleared after clearing `stage`

	A stage number that is not a whole number >= 1 is a bug: it raises.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Balance = require(ReplicatedStorage.Shared.config.Balance)
local Health = require(script.Parent.Health)

type BigNum = BigNum.BigNum

export type EnemyKind = "melee" | "shooter"

export type Boss = {
	read horde: boolean,
}

export type Rules = {
	read recommendedPower: (stage: number) -> BigNum,
	read enemyHealth: (stage: number) -> BigNum,
	read enemyDamage: (stage: number) -> BigNum,
	read trophiesOf: (stage: number) -> BigNum,
	read rewardOf: (stage: number, padMultiplier: number) -> BigNum,
	read bossReward: (stage: number) -> BigNum,
	read hordeSize: (random: Random) -> number,
	read enemyKind: (random: Random) -> EnemyKind,
	read bossOf: (stage: number) -> Boss?,
	read highestAfterClear: (highest: number, stage: number) -> number,
}

local Stages = {}

-- Below this, rewards are rounded to whole Trophies; above it BigNum keeps
-- 15 digits anyway.
local WHOLE_LIMIT = 1e15

local function isFinite(value: unknown): boolean
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end

local function isWholeAtLeast(value: unknown, minimum: number): boolean
	return isFinite(value) and (value :: number) % 1 == 0 and (value :: number) >= minimum
end

local function validateGrowth(series: unknown, name: string): string?
	if type(series) ~= "table" then
		return `{name} must be a table`
	end
	local s = series :: any
	if not isFinite(s.first) or s.first <= 0 then
		return `{name}.first must be a finite number > 0`
	end
	if not isFinite(s.growth) or s.growth < 1 then
		return `{name}.growth must be a finite number >= 1`
	end
	return nil
end

local function checkStage(stage: number)
	if not isWholeAtLeast(stage, 1) then
		error(`Stages: stage must be a whole number >= 1, got {tostring(stage)}`, 3)
	end
end

-- first x growth^(stage - 1), as a BigNum.
local function series(first: number, growth: number, stage: number): BigNum
	return BigNum.mul(BigNum.fromNumber(first), BigNum.pow(BigNum.fromNumber(growth), stage - 1))
end

-- Returns nil if config is valid, otherwise the reason.
function Stages.validate(config: unknown): string?
	if type(config) ~= "table" then
		return "stages config must be a table"
	end
	local c = config :: any
	local problem = validateGrowth(c.recommendedPower, "recommendedPower")
		or validateGrowth(c.trophies, "trophies")
	if problem then
		return problem
	end
	local enemies = c.enemies
	if type(enemies) ~= "table" then
		return "enemies must be a table"
	end
	if not isWholeAtLeast(enemies.min, 1) then
		return "enemies.min must be a whole number >= 1"
	end
	if not isWholeAtLeast(enemies.max, enemies.min) then
		return "enemies.max must be a whole number >= enemies.min"
	end
	if not isFinite(enemies.hitsToDefeat) or enemies.hitsToDefeat <= 0 then
		return "enemies.hitsToDefeat must be a finite number > 0"
	end
	if not isFinite(enemies.hitsToDefeatPlayer) or enemies.hitsToDefeatPlayer <= 0 then
		return "enemies.hitsToDefeatPlayer must be a finite number > 0"
	end
	if not isFinite(enemies.shooterShare) or enemies.shooterShare < 0 or enemies.shooterShare > 1 then
		return "enemies.shooterShare must be a number from 0 to 1"
	end
	if type(c.bosses) ~= "table" then
		return "bosses must be a table"
	end
	if not isFinite(c.bossReward) or c.bossReward < 0 then
		return "bossReward must be a finite number >= 0"
	end
	local previous = 0
	for index, boss in c.bosses :: { any } do
		if type(boss) ~= "table" then
			return `boss {index} must be a table`
		end
		if not isWholeAtLeast(boss.stage, 1) then
			return `boss {index}: stage must be a whole number >= 1`
		end
		if boss.stage <= previous then
			return `boss {index}: stages must grow from boss to boss`
		end
		if type(boss.horde) ~= "boolean" then
			return `boss {index}: horde must be true or false`
		end
		previous = boss.stage
	end
	return nil
end

-- Raises with the reason if config is invalid.
function Stages.new(config: any, health: Health.Rules): Rules
	local problem = Stages.validate(config)
	if problem then
		error(`Stages.new: {problem}`, 2)
	end
	local powerFirst: number = config.recommendedPower.first
	local powerGrowth: number = config.recommendedPower.growth
	local trophyFirst: number = config.trophies.first
	local trophyGrowth: number = config.trophies.growth
	local hordeMin: number = config.enemies.min
	local hordeMax: number = config.enemies.max
	local shooterShare: number = config.enemies.shooterShare
	local hitsToDefeat = BigNum.fromNumber(config.enemies.hitsToDefeat)
	local hitsToDefeatPlayer = BigNum.fromNumber(config.enemies.hitsToDefeatPlayer)
	local bosses: { [number]: Boss } = {}
	for _, boss in config.bosses :: { any } do
		bosses[boss.stage] = table.freeze({ horde = boss.horde })
	end

	local function recommendedPower(stage: number): BigNum
		checkStage(stage)
		return series(powerFirst, powerGrowth, stage)
	end

	local function enemyHealth(stage: number): BigNum
		return BigNum.mul(recommendedPower(stage), hitsToDefeat)
	end

	local function enemyDamage(stage: number): BigNum
		return BigNum.div(health.maxOf(recommendedPower(stage)), hitsToDefeatPlayer)
	end

	local function trophiesOf(stage: number): BigNum
		checkStage(stage)
		local value = series(trophyFirst, trophyGrowth, stage)
		local plain = BigNum.toNumber(value)
		if plain < WHOLE_LIMIT then
			-- The tolerance keeps float noise (25.5999999) from changing the rounding.
			return BigNum.fromNumber(math.floor(plain + 0.5 + 1e-9 * plain))
		end
		return value
	end

	local function rewardOf(stage: number, padMultiplier: number): BigNum
		assert(
			isFinite(padMultiplier) and padMultiplier >= 1,
			"Stages.rewardOf: padMultiplier must be a finite number >= 1"
		)
		return BigNum.mul(trophiesOf(stage), BigNum.fromNumber(padMultiplier))
	end

	local bossShare: number = config.bossReward

	local function bossReward(stage: number): BigNum
		local value = BigNum.mul(trophiesOf(stage), BigNum.fromNumber(bossShare))
		local plain = BigNum.toNumber(value)
		if plain < WHOLE_LIMIT then
			return BigNum.fromNumber(math.floor(plain + 1e-9 * plain))
		end
		return value
	end

	local function hordeSize(random: Random): number
		return random:NextInteger(hordeMin, hordeMax)
	end

	local function enemyKind(random: Random): EnemyKind
		return if random:NextNumber() < shooterShare then "shooter" else "melee"
	end

	local function bossOf(stage: number): Boss?
		checkStage(stage)
		return bosses[stage]
	end

	local function highestAfterClear(highest: number, stage: number): number
		checkStage(stage)
		assert(isWholeAtLeast(highest, 0), "Stages.highestAfterClear: highest must be a whole number >= 0")
		return math.max(highest, stage)
	end

	return table.freeze({
		recommendedPower = recommendedPower,
		enemyHealth = enemyHealth,
		enemyDamage = enemyDamage,
		trophiesOf = trophiesOf,
		rewardOf = rewardOf,
		bossReward = bossReward,
		hordeSize = hordeSize,
		enemyKind = enemyKind,
		bossOf = bossOf,
		highestAfterClear = highestAfterClear,
	})
end

Stages.default = Stages.new(Balance.stages, Health.default)

return table.freeze(Stages)

--!strict
--[[
	The only entry point for Levels. Everything that needs a Level, the cost of
	a Level or the progress bar asks this module; nothing else knows the curve.

	The Level is never stored: it is always derived from the player's Power,
	so changing the curve needs no data migration (but it does change the
	Level shown to existing players).

	  Progression.default          built from Shared.config.Balance.progression
	  Progression.new(config)      any other curve config (tests, experiments)

	Each progression offers:
	  levelOf(power)       the Level for that much Power
	  requiredFor(level)   total Power needed to reach that Level
	  costOf(level)        Power to go from that Level to the next
	  progressOf(power)    { level, current, needed, fraction } for the bar:
	                       current of needed Power gathered towards level + 1,
	                       fraction = current / needed, in [0, 1)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Balance = require(ReplicatedStorage.Shared.config.Balance)
local Curves = require(script.Parent.Curves)

type BigNum = BigNum.BigNum

export type Progress = {
	read level: number,
	read current: BigNum,
	read needed: BigNum,
	read fraction: number,
}

export type Progression = {
	read startLevel: number,
	read levelOf: (power: BigNum) -> number,
	read requiredFor: (level: number) -> BigNum,
	read costOf: (level: number) -> BigNum,
	read progressOf: (power: BigNum) -> Progress,
}

local Progression = {}

-- Raises with the reason if config is not a valid curve.
function Progression.new(config: any): Progression
	local curve = Curves.build(config)
	local startLevel = curve.startLevel
	local requiredFor = curve.requiredFor

	local function levelOf(power: BigNum): number
		-- The estimate is close; exact comparisons settle the boundary, so a
		-- Level is reached exactly when power >= requiredFor(level).
		local level = math.max(startLevel, curve.estimateLevel(power))
		while BigNum.gte(power, requiredFor(level + 1)) do
			level += 1
		end
		while level > startLevel and BigNum.lt(power, requiredFor(level)) do
			level -= 1
		end
		return level
	end

	local function costOf(level: number): BigNum
		return BigNum.sub(requiredFor(level + 1), requiredFor(level))
	end

	local function progressOf(power: BigNum): Progress
		local level = levelOf(power)
		local floor = requiredFor(level)
		local current = BigNum.sub(power, floor)
		local needed = costOf(level)
		-- Clamped: at huge magnitudes rounding must not show a full bar.
		local fraction = math.clamp(BigNum.toNumber(BigNum.div(current, needed)), 0, 0.999999)
		return table.freeze({
			level = level,
			current = current,
			needed = needed,
			fraction = fraction,
		})
	end

	return table.freeze({
		startLevel = startLevel,
		levelOf = levelOf,
		requiredFor = requiredFor,
		costOf = costOf,
		progressOf = progressOf,
	})
end

-- Returns nil if config is a valid curve, otherwise the reason.
Progression.validate = Curves.validate

-- The game's progression. Built at require time, so an invalid Balance stops
-- every script that uses Levels with a clear error instead of failing later.
Progression.default = Progression.new(Balance.progression)

return table.freeze(Progression)

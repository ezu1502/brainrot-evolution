--!strict
--[[
	Kinds of level curve. Each kind turns a configuration (from
	Shared.config.Balance) into a curve with one function:

	  requiredFor(level) -> BigNum   total Power needed to reach that Level
	                                 (0 for the start Level and below)

	Everything else (the Level for some Power, the cost of one Level, the
	progress bar) is derived from it in Shared.rules.Progression, so a new kind
	only has to define requiredFor and its own validation.

	Adding a kind: add an entry to KINDS with `validate` and `build`, then set
	`curve` in Balance. Consumers do not change.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)

export type Curve = {
	read startLevel: number,
	read requiredFor: (level: number) -> BigNum.BigNum,
	-- First guess of the Level for some Power; Progression corrects it, so it
	-- only has to be close (within a few Levels).
	read estimateLevel: (power: BigNum.BigNum) -> number,
}

type Kind = {
	read validate: (config: any) -> string?,
	read build: (config: any) -> Curve,
}

local function isFinite(value: unknown): boolean
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end

local function isWholeAtLeast(value: unknown, minimum: number): boolean
	return isFinite(value) and (value :: number) % 1 == 0 and (value :: number) >= minimum
end

-- Below this, totals are rounded up to whole Power, so the bar never shows
-- "86 / 86" without a Level up. Above it, BigNum keeps 15 digits anyway.
local WHOLE_LIMIT = 1e15

local KINDS: { [string]: Kind } = {}

--[[
	Each Level costs `growth` times the previous one, starting at `base`:
	the total to climb n Levels is base * (growth^n - 1) / (growth - 1).
]]
KINDS.exponential = {
	validate = function(config: any): string?
		if not isWholeAtLeast(config.startLevel, 0) then
			return "startLevel must be a whole number >= 0"
		elseif not isFinite(config.base) or config.base < 1 then
			return "base must be a finite number >= 1"
		elseif not isFinite(config.growth) or config.growth <= 1 then
			return "growth must be a finite number > 1"
		end
		return nil
	end,

	build = function(config: any): Curve
		local startLevel: number = config.startLevel
		local base: number = config.base
		local growth: number = config.growth
		local logGrowth = math.log10(growth)
		local scale = BigNum.fromNumber(base / (growth - 1))
		local growthBig = BigNum.fromNumber(growth)

		local function requiredFor(level: number): BigNum.BigNum
			local steps = level - startLevel
			if steps <= 0 then
				return BigNum.ZERO
			end
			-- Small totals: plain numbers, rounded up to whole Power. The
			-- tolerance keeps float noise (75.00000000001) from adding a point.
			if steps * logGrowth < 14 then
				local total = base * (growth ^ steps - 1) / (growth - 1)
				if total < WHOLE_LIMIT then
					return BigNum.fromNumber(math.ceil(total - 1e-9 * total))
				end
			end
			-- Huge totals: the same formula in BigNum. The "- 1" vanishes.
			return BigNum.mul(BigNum.sub(BigNum.pow(growthBig, steps), BigNum.ONE), scale)
		end

		local function estimateLevel(power: BigNum.BigNum): number
			if BigNum.isZero(power) then
				return startLevel
			end
			-- Inverse of the formula: n = log(power * (growth - 1) / base + 1) / log(growth).
			local inner = BigNum.add(BigNum.div(power, scale), BigNum.ONE)
			return startLevel + math.floor(BigNum.log10(inner) / logGrowth)
		end

		return table.freeze({
			startLevel = startLevel,
			requiredFor = requiredFor,
			estimateLevel = estimateLevel,
		})
	end,
}

local Curves = {}

-- Names of the available kinds, sorted.
function Curves.kinds(): { string }
	local names = {}
	for name in KINDS do
		table.insert(names, name)
	end
	table.sort(names)
	return names
end

-- Returns nil if config describes a valid curve, otherwise the reason.
function Curves.validate(config: unknown): string?
	if type(config) ~= "table" then
		return "curve config must be a table"
	end
	local kind = KINDS[(config :: any).curve]
	if not kind then
		return `unknown curve kind {tostring((config :: any).curve)}`
	end
	return kind.validate(config)
end

-- Builds the curve; raises with the reason if config is invalid.
function Curves.build(config: any): Curve
	local problem = Curves.validate(config)
	if problem then
		error(`Curves.build: {problem}`, 2)
	end
	return KINDS[config.curve].build(config)
end

return table.freeze(Curves)

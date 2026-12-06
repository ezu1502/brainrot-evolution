--!strict
--[[
	The Rebirth rules: when the next Rebirth is allowed and what the Rebirths
	multiply. Shared: the server applies a Rebirth with them and the client
	shows the same numbers (the panel, the progress badge, click prediction).

	A Rebirth sends the Power back to zero (so the Level back to the start)
	and adds one to the Rebirth count. Only one at a time: Levels above the
	requirement are lost. The Level is a reading of the Power, so the
	requirement is a Level but the check is an exact Power comparison.

	  requiredLevel(rebirths)      Level needed for the next Rebirth:
	                               levelsPerRebirth * (rebirths + 1) = 5, 10, 15...
	  requiredPower(rebirths)      Power that reaches that Level
	  canRebirth(power, rebirths)  whether the next Rebirth is allowed
	  progressOf(power, rebirths)  0..1 towards the next Rebirth (the badge)
	  multiplierOf(rebirths)       Power multiplier M(n) = (n + 1)^k

	  Rebirth.default                    from Balance.rebirth and Progression.default
	  Rebirth.new(config, progression)   any other (tests, experiments)

	TODO(Super Rebirth, decided 2026-12-05, not built yet): the multiplier
	becomes M(n, m) = (n + m)^k, where every Super Rebirth raises m. Today m is
	always 1, which is the formula above. When it comes: store the Super
	Rebirth count, add m to multiplierOf, and decide how much each Super
	Rebirth adds to m and what it resets (see the specification, section 22).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Balance = require(ReplicatedStorage.Shared.config.Balance)
local Progression = require(script.Parent.Progression)

type BigNum = BigNum.BigNum

export type Rules = {
	read requiredLevel: (rebirths: number) -> number,
	read requiredPower: (rebirths: number) -> BigNum,
	read canRebirth: (power: BigNum, rebirths: number) -> boolean,
	read progressOf: (power: BigNum, rebirths: number) -> number,
	read multiplierOf: (rebirths: number) -> BigNum,
}

local Rebirth = {}

local function isFinite(value: unknown): boolean
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end

-- Returns nil if config is valid for that progression, otherwise the reason.
function Rebirth.validate(config: unknown, progression: Progression.Progression): string?
	if type(config) ~= "table" then
		return "rebirth config must be a table"
	end
	local levels = (config :: any).levelsPerRebirth
	if not isFinite(levels) or levels < 1 or levels % 1 ~= 0 then
		return "levelsPerRebirth must be a whole number >= 1"
	end
	if levels <= progression.startLevel then
		return "the first Rebirth must need a Level above the start Level"
	end
	local multiplier = (config :: any).multiplier
	if type(multiplier) ~= "table" or not isFinite(multiplier.k) or multiplier.k <= 0 then
		return "multiplier.k must be a finite number > 0"
	end
	return nil
end

-- Raises with the reason if config is invalid.
function Rebirth.new(config: any, progression: Progression.Progression): Rules
	local problem = Rebirth.validate(config, progression)
	if problem then
		error(`Rebirth.new: {problem}`, 2)
	end
	local levelsPerRebirth: number = config.levelsPerRebirth
	local k: number = config.multiplier.k

	local function requiredLevel(rebirths: number): number
		return levelsPerRebirth * (rebirths + 1)
	end

	local function requiredPower(rebirths: number): BigNum
		return progression.requiredFor(requiredLevel(rebirths))
	end

	-- Same as levelOf(power) >= requiredLevel, without computing the Level.
	local function canRebirth(power: BigNum, rebirths: number): boolean
		return BigNum.gte(power, requiredPower(rebirths))
	end

	local function progressOf(power: BigNum, rebirths: number): number
		local fraction = BigNum.toNumber(BigNum.div(power, requiredPower(rebirths)))
		return math.clamp(fraction, 0, 1)
	end

	-- TODO(Super Rebirth): (rebirths + m)^k, m raised by each Super Rebirth.
	local function multiplierOf(rebirths: number): BigNum
		return BigNum.pow(BigNum.fromNumber(rebirths + 1), k)
	end

	return table.freeze({
		requiredLevel = requiredLevel,
		requiredPower = requiredPower,
		canRebirth = canRebirth,
		progressOf = progressOf,
		multiplierOf = multiplierOf,
	})
end

-- The game's rules. Built at require time, so an invalid Balance stops every
-- script that uses Rebirths with a clear error instead of failing later.
Rebirth.default = Rebirth.new(Balance.rebirth, Progression.default)

return table.freeze(Rebirth)

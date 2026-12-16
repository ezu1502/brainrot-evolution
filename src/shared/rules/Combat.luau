--!strict
--[[
	Strike rules inside a Stage: when a strike may happen, how much damage it
	deals and what it reaches. Shared: the server decides every strike with
	them and the client uses the same numbers to show the cooldown.

	Two kinds of strike: "light" (left button) and "heavy" (right button).
	A click always gives Power; these rules only decide the strike. A strike
	asked for during its cooldown simply does not happen: it is never queued
	(decided 2026-12-08).

	Timing: each kind has its own cooldown (the heavy one is the light one
	times heavy.cooldownFactor), and a light and a heavy strike are always at
	least minGap apart, in either order, so the two never land together.

	  Combat.default                     from Balance.combat
	  Combat.new(config) / Combat.validate(config)

	  rules.cooldownOf(kind, lightCooldown?)  seconds; lightCooldown defaults
	                                     to Balance (upgrades will pass theirs)
	  rules.damageOf(power, kind, damageMultiplier?) -> BigNum
	                                     Power x multiplier (x heavy factor)
	  rules.newTimer()                   a timer with no strike yet
	  rules.canStrike(timer, kind, now, lightCooldown?) -> boolean
	  rules.afterStrike(timer, kind, now) -> Timer   the timer after a strike
	  rules.readyAt(timer, kind, lightCooldown?) -> number
	                                     the first moment that kind may strike
	  rules.radius                       studs a strike reaches
	  rules.reaches(center, point, radius?) -> boolean   is a point inside the
	                                     strike's sphere around center

	A Timer is a frozen table; `now` is any clock in seconds, as long as one
	timer always uses the same clock.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Balance = require(ReplicatedStorage.Shared.config.Balance)

type BigNum = BigNum.BigNum

export type Kind = "light" | "heavy"

export type Timer = {
	read light: number?,
	read heavy: number?,
}

export type Rules = {
	read radius: number,
	read cooldownOf: (kind: Kind, lightCooldown: number?) -> number,
	read damageOf: (power: BigNum, kind: Kind, damageMultiplier: number?) -> BigNum,
	read newTimer: () -> Timer,
	read canStrike: (timer: Timer, kind: Kind, now: number, lightCooldown: number?) -> boolean,
	read afterStrike: (timer: Timer, kind: Kind, now: number) -> Timer,
	read readyAt: (timer: Timer, kind: Kind, lightCooldown: number?) -> number,
	read reaches: (center: Vector3, point: Vector3, radius: number?) -> boolean,
}

local Combat = {}

-- Clock readings that differ by float noise still count as "on time".
local EPSILON = 1e-9

local function isFinite(value: unknown): boolean
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end

local function isPositive(value: unknown): boolean
	return isFinite(value) and (value :: number) > 0
end

local function checkKind(kind: string)
	if kind ~= "light" and kind ~= "heavy" then
		error(`Combat: unknown strike kind {tostring(kind)}`, 3)
	end
end

-- Returns nil if config is valid, otherwise the reason.
function Combat.validate(config: unknown): string?
	if type(config) ~= "table" then
		return "combat config must be a table"
	end
	local c = config :: any
	if not isPositive(c.lightCooldown) then
		return "lightCooldown must be a finite number > 0"
	end
	if type(c.heavy) ~= "table" then
		return "heavy must be a table"
	end
	if not isFinite(c.heavy.cooldownFactor) or c.heavy.cooldownFactor < 1 then
		return "heavy.cooldownFactor must be a finite number >= 1"
	end
	if not isFinite(c.heavy.damageFactor) or c.heavy.damageFactor < 1 then
		return "heavy.damageFactor must be a finite number >= 1"
	end
	if not isFinite(c.minGap) or c.minGap < 0 then
		return "minGap must be a finite number >= 0"
	end
	if not isPositive(c.radius) then
		return "radius must be a finite number > 0"
	end
	if not isPositive(c.damageMultiplier) then
		return "damageMultiplier must be a finite number > 0"
	end
	return nil
end

-- Raises with the reason if config is invalid.
function Combat.new(config: any): Rules
	local problem = Combat.validate(config)
	if problem then
		error(`Combat.new: {problem}`, 2)
	end
	local baseLightCooldown: number = config.lightCooldown
	local heavyCooldownFactor: number = config.heavy.cooldownFactor
	local heavyDamageFactor = BigNum.fromNumber(config.heavy.damageFactor)
	local minGap: number = config.minGap
	local radius: number = config.radius
	local baseDamageMultiplier: number = config.damageMultiplier

	local function cooldownOf(kind: Kind, lightCooldown: number?): number
		checkKind(kind)
		local light = lightCooldown or baseLightCooldown
		assert(isPositive(light), "Combat.cooldownOf: lightCooldown must be a finite number > 0")
		return if kind == "heavy" then light * heavyCooldownFactor else light
	end

	local function damageOf(power: BigNum, kind: Kind, damageMultiplier: number?): BigNum
		checkKind(kind)
		local multiplier = damageMultiplier or baseDamageMultiplier
		assert(isPositive(multiplier), "Combat.damageOf: damageMultiplier must be a finite number > 0")
		local damage = BigNum.mul(power, BigNum.fromNumber(multiplier))
		return if kind == "heavy" then BigNum.mul(damage, heavyDamageFactor) else damage
	end

	local function newTimer(): Timer
		local timer: Timer = {}
		return table.freeze(timer)
	end

	local function canStrike(timer: Timer, kind: Kind, now: number, lightCooldown: number?): boolean
		local cooldown = cooldownOf(kind, lightCooldown)
		local own = if kind == "light" then timer.light else timer.heavy
		local other = if kind == "light" then timer.heavy else timer.light
		if own and now - own < cooldown - EPSILON then
			return false
		end
		if other and now - other < minGap - EPSILON then
			return false
		end
		return true
	end

	local function readyAt(timer: Timer, kind: Kind, lightCooldown: number?): number
		local own = if kind == "light" then timer.light else timer.heavy
		local other = if kind == "light" then timer.heavy else timer.light
		local at = -math.huge
		if own then
			at = math.max(at, own + cooldownOf(kind, lightCooldown))
		end
		if other then
			at = math.max(at, other + minGap)
		end
		return at
	end

	local function afterStrike(timer: Timer, kind: Kind, now: number): Timer
		checkKind(kind)
		if kind == "light" then
			return table.freeze({ light = now, heavy = timer.heavy })
		end
		return table.freeze({ light = timer.light, heavy = now })
	end

	local function reaches(center: Vector3, point: Vector3, customRadius: number?): boolean
		return (point - center).Magnitude <= (customRadius or radius)
	end

	return table.freeze({
		radius = radius,
		cooldownOf = cooldownOf,
		damageOf = damageOf,
		newTimer = newTimer,
		canStrike = canStrike,
		afterStrike = afterStrike,
		readyAt = readyAt,
		reaches = reaches,
	})
end

Combat.default = Combat.new(Balance.combat)

return table.freeze(Combat)

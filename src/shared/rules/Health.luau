--!strict
--[[
	The player's health inside a Stage. Kept apart from Humanoid.Health,
	which cannot hold the sizes Power reaches: the health is a BigNum and the
	Humanoid is only zeroed when the player dies.

	  max health  = Power x perPower, never below `minimum`
	                (100 Power -> 70; 0 Power -> 50)
	  recovery    regenPerSecond of the max health per second, starting
	              regenDelay seconds after the last strike made (any strike,
	              even one that hits nothing). Taking damage does not stop it.

	  Health.default                     from Balance.health
	  Health.new(config) / Health.validate(config)

	  rules.maxOf(power) -> BigNum
	  rules.regenerate(current, max, dt, sinceStrike?) -> BigNum
	        the health after `dt` seconds, when the last strike was
	        `sinceStrike` seconds ago at the END of that time (nil: no strike
	        yet). Only the part of dt past the delay heals; never above max.

	The Max Health Upgrade (Phase 5) multiplies maxOf where the server uses
	it (features/Fighting, Stats.healthFactorOf).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Balance = require(ReplicatedStorage.Shared.config.Balance)

type BigNum = BigNum.BigNum

export type Rules = {
	read maxOf: (power: BigNum) -> BigNum,
	read regenerate: (current: BigNum, max: BigNum, dt: number, sinceStrike: number?) -> BigNum,
}

local Health = {}

local function isFinite(value: unknown): boolean
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end

-- Returns nil if config is valid, otherwise the reason.
function Health.validate(config: unknown): string?
	if type(config) ~= "table" then
		return "health config must be a table"
	end
	local c = config :: any
	if not isFinite(c.perPower) or c.perPower <= 0 then
		return "perPower must be a finite number > 0"
	end
	if not isFinite(c.minimum) or c.minimum < 1 then
		return "minimum must be a finite number >= 1"
	end
	if not isFinite(c.regenPerSecond) or c.regenPerSecond < 0 then
		return "regenPerSecond must be a finite number >= 0"
	end
	if not isFinite(c.regenDelay) or c.regenDelay < 0 then
		return "regenDelay must be a finite number >= 0"
	end
	return nil
end

-- Raises with the reason if config is invalid.
function Health.new(config: any): Rules
	local problem = Health.validate(config)
	if problem then
		error(`Health.new: {problem}`, 2)
	end
	local perPower = BigNum.fromNumber(config.perPower)
	local minimum = BigNum.fromNumber(config.minimum)
	local regenPerSecond: number = config.regenPerSecond
	local regenDelay: number = config.regenDelay

	local function maxOf(power: BigNum): BigNum
		local max = BigNum.mul(power, perPower)
		return if BigNum.lt(max, minimum) then minimum else max
	end

	local function regenerate(current: BigNum, max: BigNum, dt: number, sinceStrike: number?): BigNum
		assert(isFinite(dt) and dt >= 0, "Health.regenerate: dt must be a finite number >= 0")
		if BigNum.gte(current, max) then
			return max
		end
		local healing = dt
		if sinceStrike then
			-- Only the time past the delay counts.
			healing = math.min(dt, sinceStrike - regenDelay)
		end
		if healing <= 0 then
			return current
		end
		local gain = BigNum.mul(max, BigNum.fromNumber(regenPerSecond * healing))
		local healed = BigNum.add(current, gain)
		return if BigNum.gt(healed, max) then max else healed
	end

	return table.freeze({
		maxOf = maxOf,
		regenerate = regenerate,
	})
end

Health.default = Health.new(Balance.health)

return table.freeze(Health)

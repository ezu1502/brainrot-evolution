--!strict
--[[
	When Power bubbles appear and which multiplier they carry. Pure: the
	random source is given, so it is tested with a fake one.

	While a player is on a Training Pad:
	  * every rollInterval seconds each type rolls its own chance (the better
	    ones are rarer), so several may appear at once;
	  * at most maxOnScreen are there at a time: rolls with no room are lost,
	    the rarer types taking the room first;
	  * if nothing appeared for guaranteeAfter seconds, one is guaranteed: a
	    second, weighted draw picks its multiplier.
	Time counts only while on a pad, and is not reset by stepping off.

	  Bubbles.validate(config) / Bubbles.new(config, random)
	    rules.roll()  -> { multiplier }   types that came up in one roll
	    rules.pick()  -> multiplier       the guaranteed one's draw
	    rules.newSpawner() -> { advance(dt, onScreen) -> { multiplier } }
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Pacer = require(ReplicatedStorage.Shared.core.Pacer)

export type Spawner = {
	-- dt seconds on a pad, with onScreen bubbles already there: the
	-- multipliers of the bubbles that appear now.
	read advance: (dt: number, onScreen: number) -> { number },
}

export type Rules = {
	read roll: () -> { number },
	read pick: () -> number,
	read newSpawner: () -> Spawner,
}

type Type = { multiplier: number, chance: number, weight: number }

-- After a stall, at most this much time is turned into rolls at once.
local MAX_STEP = 1

local Bubbles = {}

local function isFinite(value: unknown): boolean
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end

-- Returns nil if the config is valid, otherwise the reason.
function Bubbles.validate(config: unknown): string?
	if type(config) ~= "table" then
		return "bubble config must be a table"
	end
	local c = config :: any
	for _, name in { "rollInterval", "lifetime", "guaranteeAfter" } do
		if not isFinite(c[name]) or c[name] <= 0 then
			return `{name} must be a finite number > 0`
		end
	end
	if not isFinite(c.maxOnScreen) or c.maxOnScreen < 1 or c.maxOnScreen % 1 ~= 0 then
		return "maxOnScreen must be a whole number >= 1"
	end
	if type(c.types) ~= "table" or #c.types == 0 then
		return "types must be a non-empty list"
	end
	local previous = 1
	local weights = 0
	for index, entry in c.types do
		if type(entry) ~= "table" then
			return `type {index} must be a table`
		end
		if not isFinite(entry.multiplier) or entry.multiplier <= previous or entry.multiplier % 1 ~= 0 then
			return `type {index}: multiplier must be a whole number above the previous one (and above 1)`
		end
		previous = entry.multiplier
		if not isFinite(entry.chance) or entry.chance < 0 or entry.chance > 1 then
			return `type {index}: chance must be between 0 and 1`
		end
		if not isFinite(entry.weight) or entry.weight < 0 then
			return `type {index}: weight must be a number >= 0`
		end
		weights += entry.weight
	end
	if weights <= 0 then
		return "at least one weight must be above 0"
	end
	return nil
end

-- random() returns a number in [0, 1). Raises with the reason if invalid.
function Bubbles.new(config: any, random: () -> number): Rules
	local problem = Bubbles.validate(config)
	if problem then
		error(`Bubbles.new: {problem}`, 2)
	end
	local types: { Type } = config.types
	local rollInterval: number = config.rollInterval
	local maxOnScreen: number = config.maxOnScreen
	local guaranteeAfter: number = config.guaranteeAfter
	local totalWeight = 0
	for _, entry in types do
		totalWeight += entry.weight
	end

	-- Rarest (highest) first, so it takes the room when there is little.
	local function roll(): { number }
		local result = {}
		for index = #types, 1, -1 do
			local entry = types[index]
			if random() < entry.chance then
				table.insert(result, entry.multiplier)
			end
		end
		return result
	end

	local function pick(): number
		local remaining = random() * totalWeight
		for _, entry in types do
			remaining -= entry.weight
			if remaining < 0 then
				return entry.multiplier
			end
		end
		return types[#types].multiplier
	end

	local function newSpawner(): Spawner
		local pacer = Pacer.new(1 / rollInterval, MAX_STEP)
		local sinceLast = 0

		local function advance(dt: number, onScreen: number): { number }
			if not (dt > 0) then
				return {}
			end
			sinceLast += math.min(dt, MAX_STEP)
			local appeared = {}
			for _ = 1, pacer.step(dt) do
				for _, multiplier in roll() do
					if onScreen + #appeared < maxOnScreen then
						table.insert(appeared, multiplier)
					end
				end
			end
			if #appeared == 0 and sinceLast >= guaranteeAfter and onScreen < maxOnScreen then
				table.insert(appeared, pick())
			end
			if #appeared > 0 then
				sinceLast = 0
			end
			return appeared
		end

		return table.freeze({ advance = advance })
	end

	return table.freeze({ roll = roll, pick = pick, newSpawner = newSpawner })
end

return table.freeze(Bubbles)

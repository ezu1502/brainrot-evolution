--!strict
--[[
	Shape of the persisted player data.

	Changing the shape: raise VERSION and add migrations[oldVersion], which
	turns data of that version into the next one. Never edit a migration that
	has already run against real players.

	Version 5 (phase 5):
	  meta.createdAt     Unix time the profile was created
	  meta.sessionCount  sessions opened so far
	  stats.power        the player's Power, a BigNum in its serialized text
	                     form ("0e0" for zero). The Level is derived from it
	                     and never stored.
	  stats.rebirths     Rebirths done so far, a whole number (version 3).
	  stats.trophies     Trophies owned, a BigNum in text form (version 4).
	  stats.highestStageCleared  the highest Stage ever cleared, 0 for none
	                     (version 4).
	  stats.upgrades     the level of each Upgrade bought, by id (version 5);
	                     an Upgrade never bought is missing (level 0). Kept
	                     after a Rebirth.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)

local Schema = {}

Schema.VERSION = 5

local ZERO_TEXT = BigNum.serialize(BigNum.ZERO)

Schema.migrations = {
	-- 1 -> 2: adds Power, starting at zero. Everything else is kept as is.
	[1] = function(data: any): any
		-- Version 1 never had stats: finding them means the record is not what
		-- it claims to be, so refuse it (the record stays untouched).
		assert(data.stats == nil, "version 1 data already has stats")
		data.stats = { power = ZERO_TEXT }
		return data
	end,
	-- 2 -> 3: adds the Rebirth count, starting at zero. Power and the rest are
	-- kept as they are.
	[2] = function(data: any): any
		assert(type(data.stats) == "table", "version 2 data has no stats")
		assert(data.stats.rebirths == nil, "version 2 data already has rebirths")
		data.stats.rebirths = 0
		return data
	end,
	-- 3 -> 4: adds Trophies and Stage progress, both starting at zero.
	[3] = function(data: any): any
		assert(type(data.stats) == "table", "version 3 data has no stats")
		assert(data.stats.trophies == nil, "version 3 data already has trophies")
		assert(data.stats.highestStageCleared == nil, "version 3 data already has highestStageCleared")
		data.stats.trophies = ZERO_TEXT
		data.stats.highestStageCleared = 0
		return data
	end,
	-- 4 -> 5: adds the Upgrades, none bought yet.
	[4] = function(data: any): any
		assert(type(data.stats) == "table", "version 4 data has no stats")
		assert(data.stats.upgrades == nil, "version 4 data already has upgrades")
		data.stats.upgrades = {}
		return data
	end,
} :: { [number]: (data: any) -> any }

-- Only for a player confirmed to have no save.
function Schema.default(now: number): any
	return {
		meta = {
			createdAt = now,
			sessionCount = 0,
		},
		stats = {
			power = ZERO_TEXT,
			rebirths = 0,
			trophies = ZERO_TEXT,
			highestStageCleared = 0,
			upgrades = {},
		},
	}
end

local function isCount(value: unknown): boolean
	return type(value) == "number" and value >= 0 and value % 1 == 0 and value < math.huge
end

-- A DataStore silently drops or rejects other shapes, so refuse them here.
local function findUnstorable(value: unknown, path: string, depth: number): string?
	local kind = type(value)
	if kind == "string" then
		return if utf8.len(value :: string) then nil else `{path} is not valid UTF-8`
	elseif kind == "boolean" then
		return nil
	elseif kind == "number" then
		local n = value :: number
		return if n == n and math.abs(n) < math.huge then nil else `{path} is not finite`
	elseif kind ~= "table" then
		return `{path} has unstorable type {kind}`
	elseif depth > 20 then
		return `{path} is nested too deeply`
	end

	local source = value :: { [any]: any }
	local count, stringKeys = 0, 0
	for key, child in source do
		count += 1
		if type(key) == "string" then
			stringKeys += 1
		elseif type(key) ~= "number" then
			return `{path} has a key of type {type(key)}`
		end
		local problem = findUnstorable(child, `{path}.{tostring(key)}`, depth + 1)
		if problem then
			return problem
		end
	end

	if stringKeys == 0 then
		for index = 1, count do
			if source[index] == nil then
				return `{path} is a sparse array`
			end
		end
	elseif stringKeys ~= count then
		return `{path} mixes string and number keys`
	end
	return nil
end

-- Returns nil when data is valid for VERSION, otherwise the reason.
function Schema.validate(data: unknown): string?
	if type(data) ~= "table" then
		return "data is not a table"
	end
	local meta = (data :: any).meta
	if type(meta) ~= "table" then
		return "meta is missing"
	end
	if not isCount(meta.createdAt) then
		return "meta.createdAt is invalid"
	end
	if not isCount(meta.sessionCount) then
		return "meta.sessionCount is invalid"
	end
	local stats = (data :: any).stats
	if type(stats) ~= "table" then
		return "stats is missing"
	end
	-- deserialize accepts only canonical, non-negative BigNum text.
	if BigNum.deserialize(stats.power) == nil then
		return "stats.power is invalid"
	end
	if not isCount(stats.rebirths) then
		return "stats.rebirths is invalid"
	end
	if BigNum.deserialize(stats.trophies) == nil then
		return "stats.trophies is invalid"
	end
	if not isCount(stats.highestStageCleared) then
		return "stats.highestStageCleared is invalid"
	end
	if type(stats.upgrades) ~= "table" then
		return "stats.upgrades is missing"
	end
	-- Ids are texts and levels whole numbers; an id no longer in Balance is
	-- kept as it is (harmless), so removing an Upgrade needs no migration.
	for id, level in stats.upgrades do
		if type(id) ~= "string" or not isCount(level) then
			return "stats.upgrades is invalid"
		end
	end
	return findUnstorable(data, "data", 0)
end

return table.freeze(Schema)

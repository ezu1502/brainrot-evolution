--!strict
--[[
	Shape of the persisted player data.

	Changing the shape: raise VERSION and add migrations[oldVersion], which
	turns data of that version into the next one. Never edit a migration that
	has already run against real players.
]]

local Schema = {}

Schema.VERSION = 1

Schema.migrations = {} :: { [number]: (data: any) -> any }

-- Only for a player confirmed to have no save.
function Schema.default(now: number): any
	return {
		meta = {
			createdAt = now,
			sessionCount = 0,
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
	return findUnstorable(data, "data", 0)
end

return table.freeze(Schema)

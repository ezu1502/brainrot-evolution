--!strict
--[[
	Where the TELEPORT button can take a player (decided 2026-12-10). Pure and
	shared: the server decides with it, the client greys out the same tiles.

	A destination is a kind in a world, with an index:
	  "World1:stage:3"   Stage 3 of World 1
	Only the "stage" kind exists now. Another kind of place (a plaza, the
	training area...) is one more entry in KINDS plus what the server does
	there; the ids, the remote, the panel and the catalog stay the same.

	Rule for Stages (decided 2026-12-08, kept 2026-12-10): free teleport to
	any Stage BEFORE the last one cleared (who cleared Stage 30 picks 1 to 29),
	among the Stages that exist in the map.

	  Destinations.id(world, kind, index) -> string
	  Destinations.parse(id) -> Destination?
	  Destinations.isOpen(destination, highestStageCleared) -> boolean
	  Destinations.kinds() -> { string }
]]

export type Destination = {
	read world: string,
	read kind: string,
	read index: number,
}

type Kind = {
	read isOpen: (index: number, highestStageCleared: number) -> boolean,
}

local KINDS: { [string]: Kind } = {
	stage = {
		isOpen = function(index: number, highestStageCleared: number): boolean
			return index >= 1 and index < highestStageCleared
		end,
	},
}

local Destinations = {}

-- Longest id accepted from a client.
Destinations.MAX_ID_LENGTH = 64

function Destinations.id(world: string, kind: string, index: number): string
	return `{world}:{kind}:{index}`
end

-- The destination an id names, or nil for anything else.
function Destinations.parse(id: unknown): Destination?
	if type(id) ~= "string" or #id > Destinations.MAX_ID_LENGTH then
		return nil
	end
	local world, kind, indexText = string.match(id, "^([%w_]+):([%a]+):(%d+)$")
	local index = tonumber(indexText)
	if not world or not kind or not index or KINDS[kind] == nil then
		return nil
	end
	return table.freeze({ world = world, kind = kind, index = index })
end

function Destinations.isOpen(destination: Destination, highestStageCleared: number): boolean
	local kind = KINDS[destination.kind]
	return kind ~= nil and kind.isOpen(destination.index, highestStageCleared)
end

function Destinations.kinds(): { string }
	local names = {}
	for name in KINDS do
		table.insert(names, name)
	end
	table.sort(names)
	return names
end

return table.freeze(Destinations)

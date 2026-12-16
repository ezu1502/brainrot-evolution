--!strict
--[[
	The TELEPORT button, run by the server (decided 2026-12-10).

	On joining, each player gets the catalog: every destination of the map,
	by world (TeleportCatalog). The client greys out what is not open with
	the same rule (Shared.rules.Destinations); the server decides.

	Teleport(id): the destination must exist in the map and be open to the
	player (Stages: before the last one they cleared), and the player must be
	alive and not on a run. Then, for a Stage, a run starts there (full
	health; Fighting.beginAt) and the character is moved to the room's
	Arrival. The teleport itself grants nothing.

	Skip Stage (Robux, Phase 9, decided 2026-12-15): skip(player, useCredit)
	takes the player to the next Stage NOT yet unlocked (the one after the
	next to clear) and starts a run there; the Stage skipped is not cleared
	and pays nothing. Same conditions (alive, not on a run); it must exist in
	the map. It takes a "skipStage" purchase credit (useCredit) only when it
	can go. skipTarget(player) -> stage? says where it would go.

	A new kind of destination: one entry in Shared.rules.Destinations and one
	in ARRIVE below (where it lands and what starts there).

	Dependencies are injected so tests can drive it without a world:
	  net         { on(name, handler), send(name, player, payload) }
	  playerData  { get(player) -> data? }
	  rooms       () -> { [number]: Room }   (WorldStages.rooms)
	  fighting    { inJourney(player), isDead(player), beginAt(player, stage) }
	  moveTo      (player, position)          the character to that point
	  onPlayer    (callback(player))          every player, present and joining
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Destinations = require(ReplicatedStorage.Shared.rules.Destinations)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local WorldStages = require(script.Parent.Parent.platform.WorldStages)

export type Dependencies = {
	read net: {
		read on: (name: string, handler: (player: Player, ...any) -> ()) -> (),
		read send: (name: string, player: Player, payload: unknown) -> (),
	},
	read playerData: {
		read get: (player: Player) -> any,
	},
	read rooms: () -> { [number]: WorldStages.Room },
	read fighting: {
		read inJourney: (player: Player) -> boolean,
		read isDead: (player: Player) -> boolean,
		read beginAt: (player: Player, stage: number) -> boolean,
	},
	read moveTo: (player: Player, position: Vector3) -> (),
	read onPlayer: (callback: (player: Player) -> ()) -> (),
}

export type CatalogEntry = { id: string, kind: string, index: number }
export type Catalog = { worlds: { { id: string, destinations: { CatalogEntry } } } }

-- A teleport lands this high above the room's Arrival anchor.
local LIFT = Vector3.new(0, 3, 0)

local Teleporting = {}

function Teleporting.new(dependencies: Dependencies)
	local feature = {}

	local function roomOf(world: string, stage: number): WorldStages.Room?
		local room = dependencies.rooms()[stage]
		if room and (room.world or "World1") == world then
			return room
		end
		return nil
	end

	-- Per kind: where it lands, after starting what it needs; nil refuses.
	local ARRIVE: { [string]: (player: Player, destination: Destinations.Destination) -> Vector3? } = {
		stage = function(player: Player, destination: Destinations.Destination): Vector3?
			local room = roomOf(destination.world, destination.index)
			if room == nil then
				return nil
			end
			local landing = room.arrival or room.volume.Position
			if not dependencies.fighting.beginAt(player, destination.index) then
				return nil
			end
			return landing + LIFT
		end,
	}

	-- Every destination of the map, by world, in order.
	function feature.catalog(): Catalog
		local byWorld: { [string]: { CatalogEntry } } = {}
		for stage, room in dependencies.rooms() do
			local world = room.world or "World1"
			local list = byWorld[world] or {}
			byWorld[world] = list
			table.insert(list, { id = Destinations.id(world, "stage", stage), kind = "stage", index = stage })
		end
		type World = { id: string, destinations: { CatalogEntry } }
		local worlds: { World } = {}
		for world, list in byWorld do
			table.sort(list, function(a: CatalogEntry, b: CatalogEntry): boolean
				return a.index < b.index
			end)
			table.insert(worlds, { id = world, destinations = list })
		end
		table.sort(worlds, function(a: World, b: World): boolean
			return a.id < b.id
		end)
		return { worlds = worlds }
	end

	function feature.skipTarget(player: Player): number?
		local data = dependencies.playerData.get(player)
		if data == nil or dependencies.fighting.inJourney(player) or dependencies.fighting.isDead(player) then
			return nil
		end
		local target = Stats.highestStageClearedOf(data) + 2
		return if dependencies.rooms()[target] then target else nil
	end

	-- useCredit takes the credit; refund gives it back if the run could not
	-- start after all.
	function feature.skip(player: Player, useCredit: (player: Player) -> boolean, refund: (player: Player) -> ()): boolean
		local target = feature.skipTarget(player)
		if target == nil then
			return false
		end
		local room = dependencies.rooms()[target]
		local destination = Destinations.parse(Destinations.id(room.world or "World1", "stage", target))
		if destination == nil or not useCredit(player) then
			return false
		end
		local landing = ARRIVE.stage(player, destination)
		if landing == nil then
			refund(player)
			return false
		end
		dependencies.moveTo(player, landing)
		return true
	end

	-- Takes the player there if they may go; returns whether it did.
	function feature.teleport(player: Player, id: string): boolean
		local destination = Destinations.parse(id)
		local data = dependencies.playerData.get(player)
		if destination == nil or data == nil then
			return false
		end
		if dependencies.fighting.inJourney(player) or dependencies.fighting.isDead(player) then
			return false
		end
		if not Destinations.isOpen(destination, Stats.highestStageClearedOf(data)) then
			return false
		end
		local arrive = ARRIVE[destination.kind]
		local landing = if arrive then arrive(player, destination) else nil
		if landing == nil then
			return false
		end
		dependencies.moveTo(player, landing)
		return true
	end

	function feature.init()
		dependencies.net.on("Teleport", function(player: Player, id: string)
			feature.teleport(player, id)
		end)
		dependencies.onPlayer(function(player: Player)
			dependencies.net.send("TeleportCatalog", player, feature.catalog())
		end)
	end

	return table.freeze(feature)
end

return table.freeze(Teleporting)

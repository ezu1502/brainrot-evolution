--!strict
--[[
	Reads the Stage rooms from the world, for the Fighting feature. A room is a
	model tagged "StageRoom" with a `StageIndex` attribute and, somewhere
	inside it (as the map builds them, under Anchors), parts named:
	  RoomVolume       the box of the room: a player inside it is in the Stage
	  EnemySpawn_1..8  where enemies appear
	  BossSpawn        where the boss appears (boss rooms only, optional)
	  Arrival          where a teleport to the Stage puts the player
	The room's `WorldId` attribute names its world (World1 by default).
	  EntryFloor       (under a "Collision" folder) the floor of the corridor
	                   that leads into the room; its column is the corridor
	and, inside it, models tagged "ReturnPad" (attributes Multiplier, Paid)
	with a part named PadZone: standing in it is standing on the pad.
	Only the rooms in Workspace count (tests pass another root). The map does
	not move, so the rooms are read once and kept.

	  WorldStages.read(root?) -> { [stage]: Room }
	  WorldStages.rooms()                       the Workspace's, cached
	  WorldStages.inRoute(rooms, position)      inside a room or a corridor
	                                            (with a margin): not the plaza
	  WorldStages.spawnPoints(root?) -> { Vector3 }  the plaza's SpawnPoint_N
	  WorldStages.problems(largestHorde, root?, bossStages?)
	      bossStages = { [stage]: true } from Balance: a room whose
	      IsBossRoom disagrees, or a boss room without BossSpawn, is reported
]]

local CollectionService = game:GetService("CollectionService")

export type Box = { read cframe: CFrame, read size: Vector3 }

export type ReturnPad = {
	read multiplier: number,
	read paid: boolean,
	read zone: CFrame,
	read size: Vector3,
}

export type Room = {
	read index: number,
	read volume: CFrame,
	read size: Vector3,
	read spawns: { Vector3 }, -- EnemySpawn_1, _2... in order
	read bossSpawn: Vector3?,
	read world: string?, -- WorldId, e.g. "World1"
	read arrival: Vector3?, -- where a teleport lands
	read corridors: { Box }?, -- the corridor(s) leading into the room
	read returnPads: { ReturnPad }?,
}

-- How far around rooms and corridors still counts as "on the route": the
-- walls between them are not inside any box, so a player passing a gate is
-- never taken for someone back in the plaza.
local ROUTE_MARGIN = 4
-- A corridor is this tall above its floor.
local CORRIDOR_HEIGHT = 24

local WorldStages = {}

local TAG = "StageRoom"

type Numbered = { number: number, position: Vector3 }

local function spawnsOf(model: Instance): { Vector3 }
	local numbered: { Numbered } = {}
	for _, part in model:GetDescendants() do
		local number = tonumber(string.match(part.Name, "^EnemySpawn_(%d+)$"))
		if number and part:IsA("BasePart") then
			table.insert(numbered, { number = number, position = part.Position })
		end
	end
	table.sort(numbered, function(a: Numbered, b: Numbered): boolean
		return a.number < b.number
	end)
	local result = {}
	for _, entry in numbered do
		table.insert(result, entry.position)
	end
	return result
end

local function corridorsOf(model: Instance): { Box }
	local result = {}
	for _, part in model:GetDescendants() do
		if part.Name == "EntryFloor" and part:IsA("BasePart") and part.Parent and part.Parent.Name == "Collision" then
			local top = part.Position.Y + part.Size.Y / 2
			local center = Vector3.new(part.Position.X, top + CORRIDOR_HEIGHT / 2, part.Position.Z)
			table.insert(result, table.freeze({
				cframe = CFrame.new(center) * part.CFrame.Rotation,
				size = Vector3.new(part.Size.X, CORRIDOR_HEIGHT, part.Size.Z),
			}))
		end
	end
	return result
end

local function returnPadsOf(model: Instance): { ReturnPad }
	local result = {}
	for _, pad in model:GetDescendants() do
		if not CollectionService:HasTag(pad, "ReturnPad") then
			continue
		end
		local zone = pad:FindFirstChild("PadZone", true)
		local multiplier = pad:GetAttribute("Multiplier")
		if zone and zone:IsA("BasePart") and type(multiplier) == "number" then
			table.insert(result, table.freeze({
				multiplier = multiplier,
				paid = pad:GetAttribute("Paid") == true,
				zone = zone.CFrame,
				size = zone.Size,
			}))
		end
	end
	table.sort(result, function(a: ReturnPad, b: ReturnPad): boolean
		return a.multiplier < b.multiplier
	end)
	return result
end

local function read(model: Instance): Room?
	local index = model:GetAttribute("StageIndex")
	local volume = model:FindFirstChild("RoomVolume", true)
	if type(index) ~= "number" or not (volume and volume:IsA("BasePart")) then
		return nil
	end
	local boss = model:FindFirstChild("BossSpawn", true)
	local arrival = model:FindFirstChild("Arrival", true)
	local world = model:GetAttribute("WorldId")
	return table.freeze({
		world = if type(world) == "string" then world else "World1",
		arrival = if arrival and arrival:IsA("BasePart") then arrival.Position else nil,
		index = index,
		volume = volume.CFrame,
		size = volume.Size,
		spawns = table.freeze(spawnsOf(model)),
		bossSpawn = if boss and boss:IsA("BasePart") then boss.Position else nil,
		corridors = table.freeze(corridorsOf(model)),
		returnPads = table.freeze(returnPadsOf(model)),
	})
end

local function insideBox(cframe: CFrame, size: Vector3, point: Vector3, margin: number): boolean
	local offset = cframe:PointToObjectSpace(point)
	return math.abs(offset.X) <= size.X / 2 + margin
		and math.abs(offset.Y) <= size.Y / 2 + margin
		and math.abs(offset.Z) <= size.Z / 2 + margin
end

-- Whether a point is inside a room or a corridor, or close to one: anywhere
-- along the route of Stages, as opposed to the plaza.
function WorldStages.inRoute(rooms: { [number]: Room }, position: Vector3): boolean
	for _, room in rooms do
		if insideBox(room.volume, room.size, position, ROUTE_MARGIN) then
			return true
		end
		for _, corridor in room.corridors or {} do
			if insideBox(corridor.cframe, corridor.size, position, ROUTE_MARGIN) then
				return true
			end
		end
	end
	return false
end

-- The plaza's spawn points (parts named SpawnPoint_1, _2...), where a Return
-- Pad sends the player.
function WorldStages.spawnPoints(root: Instance?): { Vector3 }
	local result = {}
	for _, part in (root or workspace):GetDescendants() do
		if part:IsA("BasePart") and string.match(part.Name, "^SpawnPoint_%d+$") then
			table.insert(result, part.Position)
		end
	end
	return result
end

-- Every readable room under root (default Workspace), by Stage number.
function WorldStages.read(root: Instance?): { [number]: Room }
	local inside = root or workspace
	local result: { [number]: Room } = {}
	for _, model in CollectionService:GetTagged(TAG) do
		if model:IsDescendantOf(inside) then
			local room = read(model)
			if room and result[room.index] == nil then
				result[room.index] = room
			end
		end
	end
	return result
end

-- What is wrong with the rooms, for a warning at start: an index that is not
-- a whole number >= 1 or is used twice, no RoomVolume, or fewer spawns than
-- the largest horde.
function WorldStages.problems(largestHorde: number, root: Instance?, bossStages: { [number]: boolean }?): { string }
	local inside = root or workspace
	local used: { [number]: string } = {}
	local problems = {}
	for _, model in CollectionService:GetTagged(TAG) do
		if not model:IsDescendantOf(inside) then
			continue
		end
		local name = model:GetFullName()
		local index = model:GetAttribute("StageIndex")
		if type(index) ~= "number" or index % 1 ~= 0 or index < 1 then
			table.insert(problems, `{name}: StageIndex {tostring(index)} is not a whole number >= 1`)
		elseif used[index] then
			table.insert(problems, `{name}: StageIndex {index} is already used by {used[index]}`)
		else
			used[index] = name
		end
		local volume = model:FindFirstChild("RoomVolume", true)
		if not (volume and volume:IsA("BasePart")) then
			table.insert(problems, `{name}: no RoomVolume part`)
		end
		local spawns = #spawnsOf(model)
		if spawns < largestHorde then
			table.insert(problems, `{name}: {spawns} enemy spawns, a horde can have {largestHorde}`)
		end
		if bossStages and type(index) == "number" then
			local mapSays = model:GetAttribute("IsBossRoom") == true
			local gameSays = bossStages[index] == true
			if mapSays ~= gameSays then
				table.insert(problems, `{name}: IsBossRoom is {mapSays}, but Balance says {gameSays}`)
			end
			if gameSays and model:FindFirstChild("BossSpawn", true) == nil then
				table.insert(problems, `{name}: a boss Stage with no BossSpawn`)
			end
		end
	end
	return problems
end

local cached: { [number]: Room }? = nil

-- The rooms of Workspace, read once some exist.
function WorldStages.rooms(): { [number]: Room }
	local rooms = cached
	if rooms == nil then
		rooms = WorldStages.read()
		if next(rooms :: any) ~= nil then
			cached = rooms
		end
	end
	return rooms :: { [number]: Room }
end

return table.freeze(WorldStages)

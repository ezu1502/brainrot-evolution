--!strict
--[[
	Reads the Stage rooms from the world, for the Fighting feature. A room is a
	model tagged "StageRoom" with a `StageIndex` attribute and, somewhere
	inside it (as the map builds them, under Anchors), parts named:
	  RoomVolume       the box of the room: a player inside it is in the Stage
	  EnemySpawn_1..8  where enemies appear
	  BossSpawn        where the boss appears (boss rooms only, optional)
	Only the rooms in Workspace count (tests pass another root). The map does
	not move, so the rooms are read once and kept.
]]

local CollectionService = game:GetService("CollectionService")

export type Room = {
	read index: number,
	read volume: CFrame,
	read size: Vector3,
	read spawns: { Vector3 }, -- EnemySpawn_1, _2... in order
	read bossSpawn: Vector3?,
}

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

local function read(model: Instance): Room?
	local index = model:GetAttribute("StageIndex")
	local volume = model:FindFirstChild("RoomVolume", true)
	if type(index) ~= "number" or not (volume and volume:IsA("BasePart")) then
		return nil
	end
	local boss = model:FindFirstChild("BossSpawn", true)
	return table.freeze({
		index = index,
		volume = volume.CFrame,
		size = volume.Size,
		spawns = table.freeze(spawnsOf(model)),
		bossSpawn = if boss and boss:IsA("BasePart") then boss.Position else nil,
	})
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
function WorldStages.problems(largestHorde: number, root: Instance?): { string }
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

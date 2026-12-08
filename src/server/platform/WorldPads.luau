--!strict
--[[
	Reads the Training Pads and character positions from the world, for the
	TrainingPads feature. A pad is a model tagged "TrainingPad" with an
	`Index` attribute and a part named "PadZone" inside it (as the map builds
	them). Only the ones in Workspace count (tests pass another root).
]]

local CollectionService = game:GetService("CollectionService")

local WorldPads = {}

local TAG = "TrainingPad"

function WorldPads.zones(root: Instance?): { { index: number, zone: CFrame, size: Vector3 } }
	local inside = root or workspace
	local result = {}
	for _, model in CollectionService:GetTagged(TAG) do
		local index = model:GetAttribute("Index")
		if type(index) == "number" and model:IsDescendantOf(inside) then
			local zone = model:FindFirstChild("PadZone", true)
			if zone and zone:IsA("BasePart") then
				table.insert(result, { index = index, zone = zone.CFrame, size = zone.Size })
			end
		end
	end
	return result
end

-- What is wrong with the pads in the world, for a warning at start: an
-- Index that is not a row of the table (1 to count) or used twice, or a pad
-- with no PadZone. Such a pad would silently give nothing.
function WorldPads.problems(count: number, root: Instance?): { string }
	local inside = root or workspace
	local used: { [number]: string } = {}
	local problems = {}
	for _, model in CollectionService:GetTagged(TAG) do
		if not model:IsDescendantOf(inside) then
			continue
		end
		local name = model:GetFullName()
		local index = model:GetAttribute("Index")
		if type(index) ~= "number" or index % 1 ~= 0 or index < 1 or index > count then
			table.insert(problems, `{name}: Index {tostring(index)} is not a pad of the table (1 to {count})`)
		elseif used[index] then
			table.insert(problems, `{name}: Index {index} is already used by {used[index]}`)
		else
			used[index] = name
		end
		local zone = model:FindFirstChild("PadZone", true)
		if not (zone and zone:IsA("BasePart")) then
			table.insert(problems, `{name}: no PadZone part`)
		end
	end
	return problems
end

-- Where the player's living character is, or nil.
function WorldPads.positionOf(player: Player): Vector3?
	local character = player.Character
	if not character then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return nil
	end
	return root.Position
end

return table.freeze(WorldPads)

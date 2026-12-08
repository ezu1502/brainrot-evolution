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

--!strict
--[[
	The egg stands of the map (Phase 7): a model tagged "EggStand" with an
	`Index` attribute (egg N of Balance.pets.eggs) and an anchor part
	"Prompt". Each gets one Roblox E button, "Hold to Open" (held for 1 s).
	Only the ones in Workspace count (tests pass another root).

	  WorldEggs.stands(root?) -> { { index, prompt } }   in Index order
	  WorldEggs.problems(count, root?) -> { string }
	  WorldEggs.attach(onOpen(player, index), root?)

	The Pet Fuser (Phase 7): a model tagged "PetFuser" with a "Prompt" part.
	It gets an E button "Fuse Pets"; using it opens the Fuser panel on that
	player's screen (the client listens to the button itself), and the
	server only checks the player is near when they fuse.

	  WorldEggs.fuser(root?) -> BasePart?   the Fuser's Prompt part
	  WorldEggs.attachFuser(root?)          puts its E button
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Labels = require(ReplicatedStorage.Shared.content.Labels)

local WorldEggs = {}

local TAG = "EggStand"
WorldEggs.REACH = 10
WorldEggs.HOLD = 1

export type Stand = { index: number, prompt: BasePart }

function WorldEggs.stands(root: Instance?): { Stand }
	local inside = root or workspace
	local result = {}
	for _, model in CollectionService:GetTagged(TAG) do
		local index = model:GetAttribute("Index")
		local prompt = model:FindFirstChild("Prompt", true)
		if type(index) == "number" and model:IsDescendantOf(inside) and prompt and prompt:IsA("BasePart") then
			table.insert(result, { index = index, prompt = prompt })
		end
	end
	table.sort(result, function(a: Stand, b: Stand): boolean
		return a.index < b.index
	end)
	return result
end

function WorldEggs.problems(count: number, root: Instance?): { string }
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
			table.insert(problems, `{name}: Index {tostring(index)} is not an egg of the table (1 to {count})`)
		elseif used[index] then
			table.insert(problems, `{name}: Index {index} is already used by {used[index]}`)
		else
			used[index] = name
		end
		local prompt = model:FindFirstChild("Prompt", true)
		if not (prompt and prompt:IsA("BasePart")) then
			table.insert(problems, `{name}: no Prompt part`)
		end
	end
	return problems
end

function WorldEggs.attach(onOpen: (player: Player, index: number) -> (), root: Instance?)
	for _, stand in WorldEggs.stands(root) do
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "OpenPrompt"
		prompt.ActionText = Labels.pets.open
		prompt.HoldDuration = WorldEggs.HOLD
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.MaxActivationDistance = WorldEggs.REACH
		prompt.RequiresLineOfSight = false
		prompt.Parent = stand.prompt
		local index = stand.index
		prompt.Triggered:Connect(function(player: Player)
			onOpen(player, index)
		end)
	end
end

function WorldEggs.fuser(root: Instance?): BasePart?
	local inside = root or workspace
	for _, model in CollectionService:GetTagged("PetFuser") do
		local prompt = model:FindFirstChild("Prompt", true)
		if model:IsDescendantOf(inside) and prompt and prompt:IsA("BasePart") then
			return prompt
		end
	end
	return nil
end

function WorldEggs.attachFuser(root: Instance?)
	local part = WorldEggs.fuser(root)
	if part == nil then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "FusePrompt"
	prompt.ActionText = Labels.pets.fuse
	prompt.HoldDuration = 0
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = WorldEggs.REACH
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
end

return table.freeze(WorldEggs)

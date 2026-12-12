--!strict
--[[
	The egg stands of the map (Phase 7): a model tagged "EggStand" with an
	`Index` attribute (egg N of Balance.pets.eggs) and an anchor part
	"Prompt" (where the egg popup shows). Opening is done from the popup
	(Open 1, 3, 10), so the stands have no E button (decided 2026-12-11).
	Only the ones in Workspace count (tests pass another root).

	  WorldEggs.stands(root?) -> { { index, prompt } }   in Index order
	  WorldEggs.problems(count, root?) -> { string }

	The Pet Fuser (Phase 7): a model tagged "PetFuser" with a "Prompt" part.
	Its panel opens by itself near it (decided 2026-12-11: no E button); the
	server only checks the player is near when they fuse.

	  WorldEggs.fuser(root?) -> BasePart?   the Fuser's Prompt part
]]

local CollectionService = game:GetService("CollectionService")

local WorldEggs = {}

local TAG = "EggStand"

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

return table.freeze(WorldEggs)

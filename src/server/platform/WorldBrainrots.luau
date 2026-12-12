--!strict
--[[
	The Brainrot podiums of the map (Phase 6): a model tagged "BrainrotPodium"
	with an `Index` attribute (row N of Balance.brainrots) and, inside, the
	anchor parts "Prompt" (where the E button is) and "Display" (where the
	panel goes). Only the ones in Workspace count (tests pass another root).

	Each podium gets two of Roblox's own E buttons (ProximityPrompt), made
	here at start:
	  BuyPrompt     "Hold to Buy": held for 1 s, so nobody buys by accident
	  EquipPrompt   "Equip": a tap
	Each client shows only the one that fits its own state (Phase 6, step
	4); the server decides anyway, whichever is pressed.

	  WorldBrainrots.podiums(root?) -> { { index, model, prompt, display? } }
	  WorldBrainrots.problems(count, root?) -> { string }
	  WorldBrainrots.attach(onBuy(player, index), onEquip(player, index), root?)
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Labels = require(ReplicatedStorage.Shared.content.Labels)

local WorldBrainrots = {}

local TAG = "BrainrotPodium"

-- The E buttons' reach, in studs.
WorldBrainrots.REACH = 10
WorldBrainrots.HOLD = 1

export type Podium = { index: number, model: Instance, prompt: BasePart, display: BasePart? }

function WorldBrainrots.podiums(root: Instance?): { Podium }
	local inside = root or workspace
	local result = {}
	for _, model in CollectionService:GetTagged(TAG) do
		local index = model:GetAttribute("Index")
		if type(index) == "number" and model:IsDescendantOf(inside) then
			local prompt = model:FindFirstChild("Prompt", true)
			local display = model:FindFirstChild("Display", true)
			if prompt and prompt:IsA("BasePart") then
				table.insert(result, {
					index = index,
					model = model,
					prompt = prompt,
					display = if display and display:IsA("BasePart") then display else nil,
				})
			end
		end
	end
	table.sort(result, function(a: Podium, b: Podium): boolean
		return a.index < b.index
	end)
	return result
end

-- What is wrong with the podiums, for a warning at start: an Index that is
-- not a row of the table or is used twice, or a podium with no Prompt.
function WorldBrainrots.problems(count: number, root: Instance?): { string }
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
			table.insert(problems, `{name}: Index {tostring(index)} is not a Brainrot of the table (1 to {count})`)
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

local function makePrompt(name: string, action: string, hold: number, parent: Instance): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = name
	prompt.ActionText = action
	prompt.HoldDuration = hold
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = WorldBrainrots.REACH
	prompt.RequiresLineOfSight = false
	prompt.Parent = parent
	return prompt
end

-- Puts the two E buttons on every podium and reports their use.
function WorldBrainrots.attach(
	onBuy: (player: Player, index: number) -> (),
	onEquip: (player: Player, index: number) -> (),
	root: Instance?
)
	local TEXT = Labels.brainrots
	for _, podium in WorldBrainrots.podiums(root) do
		local index = podium.index
		local buy = makePrompt("BuyPrompt", TEXT.buy, WorldBrainrots.HOLD, podium.prompt)
		local equip = makePrompt("EquipPrompt", TEXT.equip, 0, podium.prompt)
		buy.Triggered:Connect(function(player: Player)
			onBuy(player, index)
		end)
		equip.Triggered:Connect(function(player: Player)
			onEquip(player, index)
		end)
	end
end

return table.freeze(WorldBrainrots)

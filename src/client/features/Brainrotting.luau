--!strict
--[[
	The Brainrot podiums on the client (Phase 6). Every podium has two E
	buttons made by the server (WorldBrainrots): BuyPrompt ("Hold to Buy")
	and EquipPrompt ("Equip"). Roblox shows only one button per key in the
	same place, so each client turns on, for itself only, the one that fits
	its own data:

	  not owned          Hold to Buy (and the price on the button)
	  owned, not worn    Equip
	  equipped           none

	The server checks everything again whichever button is used. Podiums
	stream in and out (StreamingEnabled): each one is set up when it arrives.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NumberFormat = require(ReplicatedStorage.Shared.core.NumberFormat)
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Brainrots = require(ReplicatedStorage.Shared.rules.Brainrots)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local ShownState = require(script.Parent.Parent.state.ShownState)

local TEXT = Labels.brainrots
local TAG = "BrainrotPodium"

local Brainrotting = {}

local rules = Brainrots.default
local podiums: { [Instance]: boolean } = {}

-- The shown name of a Brainrot (its id until there is one).
function Brainrotting.nameOf(id: string): string
	return (TEXT.names :: { [string]: string })[id] or id
end

-- Which button a podium shows for this data: "buy", "equip" or nil.
function Brainrotting.buttonFor(data: any, id: string): string?
	if not Stats.ownsBrainrot(data, id) then
		return "buy"
	end
	return if Stats.equippedBrainrotOf(data) == id then nil else "equip"
end

local function refresh(model: Instance)
	local shown = ShownState.current()
	local data = shown and shown.data
	local index = model:GetAttribute("Index")
	local id = if type(index) == "number" then rules.idAt(index) else nil
	local button = if data and id then Brainrotting.buttonFor(data, id) else nil
	for _, prompt in model:GetDescendants() do
		if prompt:IsA("ProximityPrompt") then
			if prompt.Name == "BuyPrompt" then
				prompt.Enabled = button == "buy"
				if id then
					prompt.ObjectText = `{Brainrotting.nameOf(id)} - {NumberFormat.short(rules.priceOf(id))} Trophies`
				end
			elseif prompt.Name == "EquipPrompt" then
				prompt.Enabled = button == "equip"
				if id then
					prompt.ObjectText = Brainrotting.nameOf(id)
				end
			end
		end
	end
end

local function track(model: Instance)
	if podiums[model] then
		return
	end
	podiums[model] = true
	refresh(model)
	-- The server's buttons may arrive after the podium.
	model.DescendantAdded:Connect(function(child: Instance)
		if child:IsA("ProximityPrompt") then
			refresh(model)
		end
	end)
end

function Brainrotting.init()
	CollectionService:GetInstanceAddedSignal(TAG):Connect(track)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(model: Instance)
		podiums[model] = nil
	end)
	local lastKey: string? = nil
	ShownState.subscribe(function(shown)
		-- Only when owned or equipped Brainrots change (not on every click).
		local data = shown.data
		if not data then
			return
		end
		local owned = {}
		for id in data.stats.brainrots.owned do
			table.insert(owned, id)
		end
		table.sort(owned)
		local key = table.concat(owned, ",") .. "|" .. tostring(Stats.equippedBrainrotOf(data))
		if key == lastKey then
			return
		end
		lastKey = key
		for model in podiums do
			refresh(model)
		end
	end)
end

function Brainrotting.start()
	for _, model in CollectionService:GetTagged(TAG) do
		track(model)
	end
end

return table.freeze(Brainrotting)

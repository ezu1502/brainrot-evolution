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

	Also, for this player only (canvas board 19):
	  * a panel over each podium: the Brainrot's NAME (the only place it
	    shows), its base ("+N / click") and its state: EQUIPPED, OWNED, the
	    price in gold (can buy) or grey (not enough Trophies);
	  * the podium's figure in the Brainrot's colour once owned (grey before),
	    until the 3D models;
	  * the "Unlocked <name>!" banner when the server says one was bought.
	The player's own body colour is set by the server (everyone sees it).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local NumberFormat = require(ReplicatedStorage.Shared.core.NumberFormat)
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local BrainrotLooks = require(ReplicatedStorage.Shared.content.BrainrotLooks)
local Brainrots = require(ReplicatedStorage.Shared.rules.Brainrots)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local Net = require(script.Parent.Parent.platform.Net)
local ShownState = require(script.Parent.Parent.state.ShownState)
local Banner = require(script.Parent.Parent.ui.Banner)
local Theme = require(script.Parent.Parent.ui.Theme)

local LOOK = Theme.brainrots

local TEXT = Labels.brainrots
local TAG = "BrainrotPodium"

local Brainrotting = {}

local rules = Brainrots.default

type Panel = { gui: BillboardGui, base: TextLabel, chip: Frame, chipText: TextLabel }
local podiums: { [Instance]: Panel | false } = {}

export type State = "equipped" | "owned" | "buy" | "poor"

-- A podium's state for this data.
function Brainrotting.stateOf(data: any, id: string): State
	if Stats.ownsBrainrot(data, id) then
		return if Stats.equippedBrainrotOf(data) == id then "equipped" else "owned"
	end
	return if BigNum.gte(Stats.trophiesOf(data), rules.priceOf(id)) then "buy" else "poor"
end

-- The colour of a Brainrot until its 3D model.
function Brainrotting.colorOf(id: string): Color3
	return (BrainrotLooks.colors :: { [string]: Color3 })[id] or BrainrotLooks.DEFAULT
end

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

local function stroked(name: string, color: Color3, height: number, parent: Instance): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, height)
	label.Font = Theme.font
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = ""
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.colors.ink
	stroke.Thickness = 3
	stroke.Parent = label
	label.Parent = parent
	return label
end

-- The panel over a podium, only on this player's screen.
local function buildPanel(id: string, display: BasePart): Panel
	local gui = Instance.new("BillboardGui")
	gui.Name = `BrainrotPanel_{id}`
	gui.Adornee = display
	gui.Size = UDim2.fromScale(LOOK.panelSize.X, LOOK.panelSize.Y)
	gui.StudsOffsetWorldSpace = Vector3.new(0, LOOK.panelHeight, 0)
	gui.MaxDistance = LOOK.panelMaxDistance
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	local layout = Instance.new("UIListLayout")
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0.03, 0)
	layout.Parent = gui
	local name = stroked("Name", Theme.colors.white, 0.36, gui)
	name.LayoutOrder = 1
	name.Text = Brainrotting.nameOf(id)
	local base = stroked("Base", LOOK.baseText, 0.26, gui)
	base.LayoutOrder = 2
	base.Text = string.format(TEXT.perClick, NumberFormat.short(BigNum.fromNumber(rules.baseOf(id))))
	local chip = Instance.new("Frame")
	chip.Name = "State"
	chip.LayoutOrder = 3
	chip.Size = UDim2.fromScale(0.62, 0.3)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.3, 0)
	corner.Parent = chip
	local border = Instance.new("UIStroke")
	border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	border.Color = Theme.colors.ink
	border.Thickness = 3
	border.Parent = chip
	local chipText = stroked("Text", Theme.colors.white, 1, chip)
	chipText.Size = UDim2.fromScale(0.9, 0.8)
	chipText.Position = UDim2.fromScale(0.05, 0.1)
	chip.Parent = gui
	local playerGui = (Players.LocalPlayer :: Player):FindFirstChildOfClass("PlayerGui")
	gui.Parent = playerGui
	return { gui = gui, base = base, chip = chip, chipText = chipText }
end

local function paintPanel(panel: Panel, state: State, id: string)
	local stroke = panel.chipText:FindFirstChildOfClass("UIStroke")
	local text, color, textColor, outlined
	if state == "equipped" then
		text, color, textColor, outlined = TEXT.equipped, LOOK.equipped, Theme.colors.white, true
	elseif state == "owned" then
		text, color, textColor, outlined = TEXT.owned, LOOK.owned, LOOK.ownedText, false
	else
		local price = `🏆 {NumberFormat.short(rules.priceOf(id))}`
		if state == "buy" then
			text, color, textColor, outlined = price, LOOK.buy, Theme.colors.white, true
		else
			text, color, textColor, outlined = price, LOOK.poor, LOOK.poorText, false
		end
	end
	panel.chipText.Text = text
	panel.chipText.TextColor3 = textColor
	panel.chip.BackgroundColor3 = color
	if stroke then
		stroke.Enabled = outlined
	end
end

local function refresh(model: Instance)
	local shown = ShownState.current()
	local data = shown and shown.data
	local index = model:GetAttribute("Index")
	local id = if type(index) == "number" then rules.idAt(index) else nil
	local button = if data and id then Brainrotting.buttonFor(data, id) else nil
	if id and data then
		local state = Brainrotting.stateOf(data, id)
		local panel = podiums[model]
		if panel == false or panel == nil then
			local display = model:FindFirstChild("Display", true)
			if display and display:IsA("BasePart") then
				panel = buildPanel(id, display)
				podiums[model] = panel
			end
		end
		if panel then
			paintPanel(panel, state, id)
		end
		-- The figure wears the Brainrot's colour once owned.
		local owned = state == "equipped" or state == "owned"
		for _, name in { "FigureBody", "FigureHead" } do
			local part = model:FindFirstChild(name, true)
			if part and part:IsA("BasePart") then
				part.Color = if owned then Brainrotting.colorOf(id) else LOOK.figureLocked
			end
		end
	end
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
	if podiums[model] ~= nil then
		return
	end
	podiums[model] = false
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
		local panel = podiums[model]
		if panel then
			panel.gui:Destroy()
		end
		podiums[model] = nil
	end)
	local lastKey: string? = nil
	ShownState.subscribe(function(shown)
		-- Only when a podium's state changes (not on every click).
		local data = shown.data
		if not data then
			return
		end
		local states = {}
		for _, id in rules.ids() do
			table.insert(states, Brainrotting.stateOf(data, id))
		end
		local key = table.concat(states, ",")
		if key == lastKey then
			return
		end
		lastKey = key
		for model in podiums do
			refresh(model)
		end
	end)
	Net.on("BrainrotUnlocked", function(payload: any)
		local id = if type(payload) == "table" then payload.id else nil
		if type(id) == "string" and rules.has(id) then
			Banner.brainrotUnlocked(Brainrotting.nameOf(id), BigNum.fromNumber(rules.baseOf(id)))
		end
	end)
end

function Brainrotting.start()
	for _, model in CollectionService:GetTagged(TAG) do
		track(model)
	end
end

return table.freeze(Brainrotting)

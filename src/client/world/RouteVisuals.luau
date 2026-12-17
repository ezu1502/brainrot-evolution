--!strict
--[[
	The route of Stages as this player's run sees it. Only looks and a local
	barrier: the server checks the order of the Stages anyway.

	  * the exit of each room (its "ExitGate" anchor) is closed by a red
	    barrier, created on this client only, until that Stage is cleared in
	    the run: only this player meets it, so players in different runs never
	    block each other;
	  * over each Return Pad, what it would pay: "+26" in gold once its Stage
	    is cleared in the run, a lock otherwise (provisional icon);
	  * over each room's door (its "StageSign" part, hidden on the map since
	    Phase 11), floating text "STAGE N" and "Recommended Power: Y" that
	    always faces the camera and shows only from near (decided 2026-12-17:
	    the big physical signs got in front of the camera).

	Rooms are found by the "StageRoom" tag as they stream in and out; the map
	itself is never changed.

	  RouteVisuals.set(active, cleared)   cleared = { [stage]: true }
	  RouteVisuals.setTrophyBonus(bonus)  pads show their reward x this
	  RouteVisuals.start()                finds the rooms (Journeying calls it)
	Looks in Theme.journey, texts in Labels.journey.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NumberFormat = require(ReplicatedStorage.Shared.core.NumberFormat)
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Stages = require(ReplicatedStorage.Shared.rules.Stages)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local Theme = require(script.Parent.Parent.ui.Theme)

type Pad = { label: TextLabel, multiplier: number }
type Decoration = { stage: number, gate: BasePart?, pads: { Pad }, destroy: () -> () }

local LOOK = Theme.journey
local TEXT = Labels.journey

local RouteVisuals = {}

local decorations: { [Instance]: Decoration } = {}
local clearedNow: { [number]: boolean } = {}
local folder: Folder? = nil

local function container(): Folder
	local existing = folder
	if existing and existing.Parent then
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = "LocalRoute"
	created.Parent = workspace
	folder = created
	return created
end

local function barrier(anchor: BasePart): BasePart
	local part = Instance.new("Part")
	part.Name = "LockedExit"
	part.Size = anchor.Size
	part.CFrame = anchor.CFrame
	part.Anchored = true
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = LOOK.gateMaterial
	part.Color = LOOK.gateColor
	-- Phase 11: an outline and a glow, so the closed exit reads at once.
	local outline = Instance.new("SelectionBox")
	outline.Name = "Outline"
	outline.Adornee = part
	outline.Color3 = LOOK.gateOutline
	outline.LineThickness = LOOK.gateOutlineThickness
	outline.SurfaceTransparency = 1
	outline.Parent = part
	local glow = Instance.new("PointLight")
	glow.Color = LOOK.gateColor
	glow.Range = LOOK.gateGlowRange
	glow.Brightness = LOOK.gateGlowBrightness
	glow.Parent = part
	part.Parent = container()
	return part
end

-- The floating "STAGE N / Recommended Power: Y" over a room's door.
local function doorText(sign: BasePart, stage: number): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Name = `StageDoor_{stage}`
	gui.Adornee = sign
	gui.Size = UDim2.fromScale(LOOK.doorTextSize.X, LOOK.doorTextSize.Y)
	gui.StudsOffsetWorldSpace = LOOK.doorTextOffset
	gui.LightInfluence = 0
	gui.MaxDistance = LOOK.doorTextMaxDistance
	gui.Parent = container()
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Vertical
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Parent = gui
	local function line(name: string, text: string, height: number, color: Color3): TextLabel
		local label = Instance.new("TextLabel")
		label.Name = name
		label.Size = UDim2.fromScale(1, height)
		label.BackgroundTransparency = 1
		label.Font = Theme.font
		label.TextScaled = true
		label.TextColor3 = color
		label.Text = text
		local stroke = Instance.new("UIStroke")
		stroke.Color = Theme.colors.ink
		stroke.Thickness = 3
		stroke.Parent = label
		label.Parent = gui
		return label
	end
	line("Stage", string.format(TEXT.doorStage, stage), 0.6, LOOK.doorStageColor)
	line("Power", string.format(TEXT.doorPower, NumberFormat.short(Stages.default.recommendedPower(stage))), 0.4, LOOK.doorPowerColor)
	return gui
end

local function padLabel(zone: BasePart): (BillboardGui, TextLabel)
	local gui = Instance.new("BillboardGui")
	gui.Name = "PadReward"
	gui.Size = UDim2.fromScale(LOOK.padTextSize.X, LOOK.padTextSize.Y)
	gui.StudsOffsetWorldSpace = Vector3.new(0, LOOK.padTextHeight, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = LOOK.padTextMaxDistance
	gui.Adornee = zone
	gui.Parent = container()
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Theme.font
	label.TextScaled = true
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.colors.ink
	stroke.Thickness = 2.5
	stroke.Parent = label
	label.Parent = gui
	return gui, label
end

-- The Trophy Bonus Upgrade the pads show (RouteVisuals.setTrophyBonus).
local bonusNow = 1

local function render(decoration: Decoration)
	local open = clearedNow[decoration.stage] == true
	local gate = decoration.gate
	if gate then
		gate.CanCollide = not open
		gate.Transparency = if open then 1 else LOOK.gateTransparency
	end
	for _, pad in decoration.pads do
		if open then
			local reward = Stats.withTrophyBonus(Stages.default.rewardOf(decoration.stage, pad.multiplier), bonusNow)
			pad.label.Text = string.format(TEXT.padReward, NumberFormat.short(reward))
			pad.label.TextColor3 = LOOK.padReward
		else
			pad.label.Text = TEXT.padLocked
			pad.label.TextColor3 = LOOK.padLocked
		end
	end
end

local function decorate(room: Instance): Decoration?
	local stage = room:GetAttribute("StageIndex")
	if type(stage) ~= "number" then
		return nil
	end
	local made: { Instance } = {}
	local gate: BasePart? = nil
	local anchor = room:FindFirstChild("ExitGate", true)
	if anchor and anchor:IsA("BasePart") then
		local part = barrier(anchor)
		gate = part
		table.insert(made, part)
	end
	local sign = room:FindFirstChild("StageSign", true)
	if sign and sign:IsA("BasePart") then
		table.insert(made, doorText(sign, stage))
	end
	local pads: { Pad } = {}
	for _, pad in room:GetDescendants() do
		local multiplier = pad:GetAttribute("Multiplier")
		local zone = pad:FindFirstChild("PadZone", true)
		if CollectionService:HasTag(pad, "ReturnPad") and type(multiplier) == "number" and zone and zone:IsA("BasePart") then
			local gui, label = padLabel(zone)
			table.insert(made, gui)
			table.insert(pads, { label = label, multiplier = multiplier })
		end
	end
	local decoration: Decoration = {
		stage = stage,
		gate = gate,
		pads = pads,
		destroy = function()
			for _, instance in made do
				instance:Destroy()
			end
		end,
	}
	render(decoration)
	return decoration
end

local function add(room: Instance)
	if decorations[room] or not room:IsDescendantOf(workspace) then
		return
	end
	local decoration = decorate(room)
	if decoration then
		decorations[room] = decoration
	end
end

local function remove(room: Instance)
	local decoration = decorations[room]
	if decoration then
		decoration.destroy()
		decorations[room] = nil
	end
end

-- Redraws only when the bonus changes (it is called on every data change).
function RouteVisuals.setTrophyBonus(bonus: number)
	if bonus == bonusNow then
		return
	end
	bonusNow = bonus
	for _, decoration in decorations do
		render(decoration)
	end
end

function RouteVisuals.set(_active: boolean, cleared: { [number]: boolean })
	table.clear(clearedNow)
	for stage in cleared do
		clearedNow[stage] = true
	end
	for _, decoration in decorations do
		render(decoration)
	end
end

-- What a pad of `stage` shows now (for tests).
function RouteVisuals.padText(stage: number, multiplier: number): string
	if clearedNow[stage] then
		return string.format(TEXT.padReward, NumberFormat.short(Stats.withTrophyBonus(Stages.default.rewardOf(stage, multiplier), bonusNow)))
	end
	return TEXT.padLocked
end

function RouteVisuals.start()
	for _, room in CollectionService:GetTagged("StageRoom") do
		add(room)
	end
	CollectionService:GetInstanceAddedSignal("StageRoom"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("StageRoom"):Connect(remove)
end

return RouteVisuals

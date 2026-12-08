--!strict
--[[
	How the Training Pads look to the local player. Only looks: the server
	decides which pad counts.

	Over each pad, a floating text that always faces the camera:
	    X3 POWER
	    2 Rebirths      (soft red glow while locked, green once unlocked)
	The surface is coloured by locked/unlocked. On the pad the player is on,
	light pulses from the centre to the edges and sparks rise from it. The
	map's own static texts (pad number, plaque) are hidden on this client.

	Pads are found by the "TrainingPad" tag as they stream in and out. All of
	this is created on the client: the map itself is never changed.

	  PadVisuals.decorate(model) -> Decoration?   (exposed for tests)
	Sizes and colours are in Theme.pads, texts in Labels.pad.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local ShownState = require(script.Parent.Parent.state.ShownState)
local PadView = require(script.Parent.Parent.state.PadView)
local Theme = require(script.Parent.Parent.ui.Theme)

local LOOK = Theme.pads
local TAG = "TrainingPad"

export type Decoration = {
	read index: number,
	read update: (rebirths: number, active: boolean) -> (),
	read animate: (time: number) -> (),
	read destroy: () -> (),
}

type Line = { front: TextLabel, copies: { TextLabel }, halos: { UIStroke } }

local PadVisuals = {}

local function textLabel(name: string, parent: Instance, y: number, height: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromScale(0, y)
	label.Size = UDim2.fromScale(1, height)
	label.Font = Theme.font
	label.TextScaled = true
	label.TextColor3 = Theme.colors.white
	label.Parent = parent
	return label
end

local function stroke(label: TextLabel, color: Color3, thickness: number, transparency: number): UIStroke
	local result = Instance.new("UIStroke")
	result.Color = color
	result.Thickness = thickness
	result.Transparency = transparency
	result.LineJoinMode = Enum.LineJoinMode.Round
	result.Parent = label
	return result
end

-- White text with the ink outline and, optionally, stacked fading halos
-- behind it (the style of the map's Return Pad texts).
local function line(billboard: BillboardGui, name: string, y: number, height: number, halos: { { number } }): Line
	local front = textLabel(name, billboard, y, height)
	front.ZIndex = 2
	stroke(front, Theme.colors.ink, 3, 0)
	local copies: { TextLabel }, strokes: { UIStroke } = {}, {}
	for index, halo in halos do
		local copy = textLabel(`{name}Glow{index}`, billboard, y, height)
		copy.TextTransparency = 1 -- only its stroke shows
		copy.ZIndex = 1
		table.insert(copies, copy)
		table.insert(strokes, stroke(copy, Theme.colors.white, halo[1], halo[2]))
	end
	return { front = front, copies = copies, halos = strokes }
end

local function setLine(target: Line, text: string, glow: Color3?)
	target.front.Text = text
	for _, copy in target.copies do
		copy.Text = text
	end
	if glow then
		for _, halo in target.halos do
			halo.Color = glow
		end
	end
end

-- Hides the static texts the map was built with.
local function hideStaticTexts(model: Instance)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("SurfaceGui") and descendant.Name == "Label" then
			descendant.Enabled = false
		elseif descendant:IsA("BasePart") and descendant.Name == "Plaque" then
			descendant.Transparency = 1
		end
	end
end

function PadVisuals.decorate(model: Instance): Decoration?
	local index = model:GetAttribute("Index")
	local surface = model:FindFirstChild("Surface", true)
	if type(index) ~= "number" or not surface or not surface:IsA("BasePart") then
		return nil
	end
	if not PadView.of(index, 0) then
		return nil -- not in the table: the server warns about it
	end
	hideStaticTexts(model)

	-- Floating text: its size is in studs, walls hide it, light does not dim it.
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "PadText"
	billboard.Adornee = surface
	billboard.Size = UDim2.fromScale(LOOK.textSize.X, LOOK.textSize.Y)
	-- In studs (ExtentsOffset would be in fractions of the thin surface).
	billboard.StudsOffsetWorldSpace = Vector3.new(0, LOOK.textHeight, 0)
	billboard.AlwaysOnTop = false
	billboard.LightInfluence = 0
	billboard.MaxDistance = LOOK.textMaxDistance
	local multiplier = line(billboard, "Multiplier", 0, 0.58, {})
	local rebirths = line(billboard, "Rebirths", 0.6, 0.4, { { 16, 0.9 }, { 10, 0.78 }, { 6, 0.5 } })
	billboard.Parent = surface

	-- The pulse: square rings growing from the centre of the top face.
	local pulse = Instance.new("SurfaceGui")
	pulse.Name = "PadPulse"
	pulse.Face = Enum.NormalId.Top
	pulse.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	pulse.PixelsPerStud = 20
	pulse.LightInfluence = 0
	pulse.Enabled = false
	local rings: { { frame: Frame, edge: UIStroke } } = {}
	for number = 1, LOOK.pulseRings do
		local frame = Instance.new("Frame")
		frame.Name = `Ring{number}`
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UDim2.fromScale(0.5, 0.5)
		frame.BackgroundColor3 = LOOK.pulseColor
		frame.BorderSizePixel = 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.12, 0)
		corner.Parent = frame
		local edge = Instance.new("UIStroke")
		edge.Color = LOOK.pulseColor
		edge.Thickness = 8
		edge.Parent = frame
		frame.Parent = pulse
		table.insert(rings, { frame = frame, edge = edge })
	end
	pulse.Parent = surface

	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "PadSparks"
	sparks.Enabled = false
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(LOOK.sparkColor)
	sparks.Rate = LOOK.sparkRate
	sparks.Lifetime = NumberRange.new(1, 1.7)
	sparks.Speed = NumberRange.new(2, 4)
	sparks.SpreadAngle = Vector2.new(8, 8)
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.LightEmission = 0.8
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0.1) })
	sparks.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	sparks.Parent = surface

	local function update(count: number, active: boolean)
		local view = PadView.of(index, count)
		if not view then
			return
		end
		setLine(multiplier, view.multiplierText, nil)
		setLine(rebirths, view.rebirthsText, if view.unlocked then LOOK.unlockedGlow else LOOK.lockedGlow)
		surface.Color = if view.unlocked then LOOK.unlockedSurface else LOOK.lockedSurface
		local on = active and view.unlocked
		pulse.Enabled = on
		sparks.Enabled = on
	end

	local function animate(time: number)
		if not pulse.Enabled then
			return
		end
		for number, ring in rings do
			local phase = (time / LOOK.pulsePeriod + (number - 1) / #rings) % 1
			ring.frame.Size = UDim2.fromScale(phase, phase)
			ring.frame.BackgroundTransparency = 0.65 + 0.35 * phase
			ring.edge.Transparency = phase
		end
	end

	local function destroy()
		billboard:Destroy()
		pulse:Destroy()
		sparks:Destroy()
	end

	return table.freeze({ index = index, update = update, animate = animate, destroy = destroy })
end

local decorations: { [Instance]: Decoration } = {}
local waiting: { [Instance]: RBXScriptConnection } = {}
local rebirths = 0
local activePad: number? = nil

local function remove(model: Instance)
	local connection = waiting[model]
	if connection then
		connection:Disconnect()
		waiting[model] = nil
	end
	local decoration = decorations[model]
	if decoration then
		decorations[model] = nil
		decoration.destroy()
	end
end

local function add(model: Instance)
	if decorations[model] then
		return
	end
	local decoration = PadVisuals.decorate(model)
	if decoration then
		local connection = waiting[model]
		if connection then
			connection:Disconnect()
			waiting[model] = nil
		end
		decorations[model] = decoration
		decoration.update(rebirths, activePad == decoration.index)
	elseif not waiting[model] then
		-- Its parts have not all arrived yet.
		waiting[model] = model.DescendantAdded:Connect(function()
			task.defer(add, model)
		end)
	end
end

function PadVisuals.init()
	ShownState.subscribe(function(shown: ShownState.Shown)
		local count = if shown.data then Stats.rebirthsOf(shown.data) else 0
		if count == rebirths and shown.pad == activePad then
			return -- this is published many times a second
		end
		rebirths, activePad = count, shown.pad
		for _, decoration in decorations do
			decoration.update(rebirths, activePad == decoration.index)
		end
	end)
end

function PadVisuals.start()
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)
	for _, model in CollectionService:GetTagged(TAG) do
		add(model)
	end
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		for _, decoration in decorations do
			decoration.animate(now)
		end
	end)
end

return table.freeze(PadVisuals)

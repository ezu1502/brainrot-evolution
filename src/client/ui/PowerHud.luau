--!strict
--[[
	Centre-bottom block of the HUD: the Power, big, with the Level bar under it
	("Lvl. 2   47 / 86", absolute values). Below the bar the block keeps the
	room of the three Power purchase buttons, which come with the rest of the
	HUD, so nothing has to move later.

	It only shows what it is given: PowerHud.set(power) with the Power to show
	(the client's prediction). The Level comes from Shared.rules.Progression.
	PowerHud.punch() bumps the number (a click); PowerHud.levelUp() marks a
	new Level, discreetly.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local NumberFormat = require(ReplicatedStorage.Shared.core.NumberFormat)
local Progression = require(ReplicatedStorage.Shared.rules.Progression)
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Theme = require(script.Parent.Theme)

local PowerHud = {}

local BAR_WIDTH = 640
local BAR_HEIGHT = 44
local BUTTON_ROW = 56 -- reserved for the purchase buttons (48 + gap)

local screen: ScreenGui
local block: Frame
local powerNumber: TextLabel
local levelText: TextLabel
local progressText: TextLabel
local fill: Frame
local powerScale: UIScale
local barGlow: UIStroke
local punchTween: Tween? = nil
local levelScale: UIScale
local glowTween: Tween? = nil
local hopTween: Tween? = nil

local function outlined(text: TextLabel, thickness: number)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.colors.ink
	stroke.Thickness = thickness
	stroke.Parent = text
end

local function label(name: string, size: number, color: Color3): TextLabel
	local result = Instance.new("TextLabel")
	result.Name = name
	result.BackgroundTransparency = 1
	result.Font = Theme.font
	result.TextSize = size
	result.TextColor3 = color
	result.AutomaticSize = Enum.AutomaticSize.XY
	result.Size = UDim2.new()
	return result
end

local function build(): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "PowerHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 10

	local scale = Instance.new("UIScale")
	scale.Parent = gui

	block = Instance.new("Frame")
	block.Name = "Block"
	block.AnchorPoint = Vector2.new(0.5, 1)
	block.Position = UDim2.new(0.5, 0, 1, -12)
	block.Size = UDim2.fromOffset(BAR_WIDTH, 0)
	block.AutomaticSize = Enum.AutomaticSize.Y
	block.BackgroundTransparency = 1
	block.Parent = gui

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = block

	-- Power: the number, with the stat's name beside it.
	local powerRow = Instance.new("Frame")
	powerRow.Name = "Power"
	powerRow.LayoutOrder = 1
	powerRow.BackgroundTransparency = 1
	powerRow.AutomaticSize = Enum.AutomaticSize.XY
	powerRow.Size = UDim2.new()
	powerRow.Parent = block
	powerScale = Instance.new("UIScale")
	powerScale.Parent = powerRow
	local rowLayout = Instance.new("UIListLayout")
	rowLayout.FillDirection = Enum.FillDirection.Horizontal
	rowLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rowLayout.Padding = UDim.new(0, 10)
	rowLayout.Parent = powerRow

	powerNumber = label("Number", 62, Theme.colors.white)
	powerNumber.LayoutOrder = 1
	powerNumber.Text = "0"
	outlined(powerNumber, Theme.stroke.large)
	powerNumber.Parent = powerRow

	local powerName = label("Name", 26, Theme.colors.gold)
	powerName.LayoutOrder = 2
	powerName.Text = Labels.power
	outlined(powerName, Theme.stroke.small)
	powerName.Parent = powerRow

	-- Level bar.
	local bar = Instance.new("Frame")
	bar.Name = "LevelBar"
	bar.LayoutOrder = 2
	bar.Size = UDim2.fromOffset(BAR_WIDTH, BAR_HEIGHT)
	bar.BackgroundColor3 = Theme.colors.ink
	bar.Parent = block
	local barCorner = Instance.new("UICorner")
	barCorner.CornerRadius = UDim.new(0.5, 0)
	barCorner.Parent = bar
	local barPadding = Instance.new("UIPadding")
	for _, side in { "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight" } do
		(barPadding :: any)[side] = UDim.new(0, 5)
	end
	barPadding.Parent = bar
	barGlow = Instance.new("UIStroke")
	barGlow.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	barGlow.Color = Theme.colors.gold
	barGlow.Thickness = 0
	barGlow.Parent = bar

	fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Theme.colors.gold
	fill.Parent = bar
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0.5, 0)
	fillCorner.Parent = fill

	levelText = label("Level", 21, Theme.colors.white)
	levelText.AnchorPoint = Vector2.new(0, 0.5)
	levelText.Position = UDim2.new(0, 17, 0.5, 0)
	levelText.ZIndex = 2
	outlined(levelText, Theme.stroke.small)
	levelText.Parent = bar
	levelScale = Instance.new("UIScale")
	levelScale.Parent = levelText

	progressText = label("Progress", 21, Theme.colors.white)
	progressText.AnchorPoint = Vector2.new(1, 0.5)
	progressText.Position = UDim2.new(1, -17, 0.5, 0)
	progressText.ZIndex = 2
	outlined(progressText, Theme.stroke.small)
	progressText.Parent = bar

	-- Room of the purchase buttons (rest of the HUD).
	local reserved = Instance.new("Frame")
	reserved.Name = "PurchaseRow"
	reserved.LayoutOrder = 3
	reserved.Size = UDim2.fromOffset(BAR_WIDTH, BUTTON_ROW)
	reserved.BackgroundTransparency = 1
	reserved.Parent = block

	-- Smaller screens: scale the whole HUD down, never up.
	local function rescale()
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local viewport = camera.ViewportSize
		scale.Scale = math.min(1, viewport.X / Theme.referenceSize.X, viewport.Y / Theme.referenceSize.Y)
	end
	rescale()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	end

	return gui
end

-- Shows this Power and its Level. nil (before the data arrives) shows nothing.
function PowerHud.set(power: BigNum.BigNum?)
	block.Visible = power ~= nil
	if not power then
		return
	end
	local progress = Progression.default.progressOf(power)
	powerNumber.Text = NumberFormat.short(power)
	levelText.Text = `{Labels.level} {progress.level}`
	progressText.Text = `{NumberFormat.short(progress.current)} / {NumberFormat.short(progress.needed)}`
	fill.Size = UDim2.fromScale(progress.fraction, 1)
end

-- A click: the number grows a little and settles back.
function PowerHud.punch()
	if punchTween then
		punchTween:Cancel()
	end
	powerScale.Scale = Theme.effects.punchScale
	local tween = TweenService:Create(powerScale, TweenInfo.new(Theme.effects.punchDuration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 })
	punchTween = tween
	tween:Play()
end

-- A new Level, discreetly: the bar glows briefly and "Lvl. N" hops. Cheap
-- to repeat, since later the Level goes up many times a second.
function PowerHud.levelUp()
	if glowTween then
		glowTween:Cancel()
	end
	if hopTween then
		hopTween:Cancel()
	end
	barGlow.Thickness = 3
	barGlow.Transparency = 0.2
	local glow = TweenService:Create(barGlow, TweenInfo.new(Theme.effects.levelUpGlow, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 1 })
	levelScale.Scale = Theme.effects.levelUpHop
	local hop = TweenService:Create(levelScale, TweenInfo.new(Theme.effects.levelUpHopDuration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 })
	glowTween, hopTween = glow, hop
	glow:Play()
	hop:Play()
end

function PowerHud.init()
	screen = build()
	PowerHud.set(nil)
	screen.Parent = (Players.LocalPlayer :: Player):FindFirstChildOfClass("PlayerGui")
end

return PowerHud

--!strict
--[[
	The Power, big, and the Level bar under it ("Lvl. 2   47 / 86", absolute
	values). Two pieces of the HUD's centre stack (slots "power" and
	"levelBar"); the shell (Hud) owns the rest of the screen.

	It only shows what it is given: PowerHud.set(power) with the Power to show
	(the client's prediction). The Level comes from Shared.rules.Progression.
	PowerHud.punch() bumps the number (a click); PowerHud.levelUp() marks a
	new Level, discreetly.
	PowerHud.setRate(text?) shows the passive gain beside the Power ("+36/s")
	and PowerHud.pulseRate() makes it hop at each passive tick.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local NumberFormat = require(ReplicatedStorage.Shared.core.NumberFormat)
local Progression = require(ReplicatedStorage.Shared.rules.Progression)
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)
local Hud = require(script.Parent.Hud)

local PowerHud = {}

local BAR_WIDTH = 640
local BAR_HEIGHT = 44

local powerRow: Frame
local bar: Frame
local powerNumber: TextLabel
local levelText: TextLabel
local progressText: TextLabel
local fill: Frame
local powerScale: UIScale
local barGlow: UIStroke
local punchTween: Tween? = nil
local levelScale: UIScale
local rateText: TextLabel
local rateScale: UIScale
local rateTween: Tween? = nil
local glowTween: Tween? = nil
local hopTween: Tween? = nil

local function build()
	-- Power: the number, with the stat's name beside it.
	powerRow = Widgets.group("Power")
	powerScale = Instance.new("UIScale")
	powerScale.Parent = powerRow
	local rowLayout = Widgets.list(powerRow, Enum.FillDirection.Horizontal, 10)
	rowLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom

	powerNumber = Widgets.text({ name = "Number", text = "0", size = 62, stroke = Theme.stroke.large })
	powerNumber.LayoutOrder = 1
	powerNumber.Parent = powerRow
	local powerName = Widgets.text({ name = "Name", text = Labels.power, size = 26, color = Theme.colors.gold, stroke = Theme.stroke.small })
	powerName.LayoutOrder = 2
	powerName.Parent = powerRow

	rateText = Widgets.text({ name = "Rate", text = "", size = 22, color = Theme.colors.green, stroke = Theme.stroke.small })
	rateText.LayoutOrder = 3
	rateText.Visible = false
	rateText.Parent = powerRow
	rateScale = Instance.new("UIScale")
	rateScale.Parent = rateText

	-- Level bar.
	bar = Instance.new("Frame")
	bar.Name = "LevelBar"
	bar.Size = UDim2.fromOffset(BAR_WIDTH, BAR_HEIGHT)
	bar.BackgroundColor3 = Theme.colors.ink
	Widgets.corner(bar, UDim.new(0.5, 0))
	Widgets.padding(bar, 5, 5, 5, 5)
	barGlow = Instance.new("UIStroke")
	barGlow.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	barGlow.Color = Theme.colors.gold
	barGlow.Thickness = 0
	barGlow.Parent = bar

	fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Theme.colors.gold
	Widgets.corner(fill, UDim.new(0.5, 0))
	Widgets.shade(fill, 0.18)
	fill.Parent = bar

	levelText = Widgets.text({ name = "Level", text = "", size = 21, stroke = Theme.stroke.small })
	levelText.AnchorPoint = Vector2.new(0, 0.5)
	levelText.Position = UDim2.new(0, 17, 0.5, 0)
	levelText.ZIndex = 2
	levelText.Parent = bar
	levelScale = Instance.new("UIScale")
	levelScale.Parent = levelText

	progressText = Widgets.text({ name = "Progress", text = "", size = 21, stroke = Theme.stroke.small })
	progressText.AnchorPoint = Vector2.new(1, 0.5)
	progressText.Position = UDim2.new(1, -17, 0.5, 0)
	progressText.ZIndex = 2
	progressText.Parent = bar
end

-- Shows this Power and its Level. nil (before the data arrives) shows nothing.
function PowerHud.set(power: BigNum.BigNum?)
	powerRow.Visible = power ~= nil
	bar.Visible = power ~= nil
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

function PowerHud.setRate(text: string?)
	rateText.Visible = text ~= nil
	if text then
		rateText.Text = text
	end
end

function PowerHud.pulseRate()
	if rateTween then
		rateTween:Cancel()
	end
	rateScale.Scale = Theme.effects.ratePulse
	local tween = TweenService:Create(rateScale, TweenInfo.new(Theme.effects.ratePulseDuration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 })
	rateTween = tween
	tween:Play()
end

-- After Hud.init: the pieces go into the HUD's centre stack.
function PowerHud.init()
	build()
	PowerHud.set(nil)
	Hud.mount("power", powerRow)
	Hud.mount("levelBar", bar)
end

return PowerHud

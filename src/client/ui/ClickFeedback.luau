--!strict
--[[
	Click feedback over the world: the floating gain ("+1") at the click, a
	small burst of sparks and a short sound. (A new Level is marked discreetly
	on the bar, by PowerHud: later on the Level goes up many times a second.)

	Everything comes from fixed pools built once, reused in turn, so clicking
	at the maximum rate never creates objects. A reused piece simply restarts
	its animation. Looks and timings come from Theme.effects and Theme.sounds.

	  ClickFeedback.gain(position, amount, silent?)  a click at that screen point
	  ClickFeedback.autoClick(amount)        an auto click: the same effects at
	                                          a random spot (Theme.effects.autoArea)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Sfx = require(script.Parent.Sfx)
local TweenService = game:GetService("TweenService")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local NumberFormat = require(ReplicatedStorage.Shared.core.NumberFormat)
local Theme = require(script.Parent.Theme)

local EFFECTS = Theme.effects
local SPARK_COLORS = { Theme.colors.gold, Theme.colors.cyan, Theme.colors.magenta, Theme.colors.white }

local ClickFeedback = {}

type Piece = { object: GuiObject, stroke: UIStroke?, tweens: { Tween } }

local screen: ScreenGui
local gains: { Piece } = {}
local sparks: { Piece } = {}
local nextGain, nextSpark = 1, 1
local random = Random.new()

local clickSound: Sound?
local lastClickSound = 0

local function stop(tweens: { Tween })
	for _, tween in tweens do
		tween:Cancel()
	end
	table.clear(tweens)
end

local function play(tweens: { Tween }, object: Instance, info: TweenInfo, goal: { [string]: any })
	local tween = TweenService:Create(object, info, goal)
	table.insert(tweens, tween)
	tween:Play()
end

local function outlinedText(name: string, size: number, color: Color3): (TextLabel, UIStroke)
	local text = Instance.new("TextLabel")
	text.Name = name
	text.BackgroundTransparency = 1
	text.Font = Theme.font
	text.TextSize = size
	text.TextColor3 = color
	text.AutomaticSize = Enum.AutomaticSize.XY
	text.Size = UDim2.new()
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.colors.ink
	stroke.Thickness = Theme.stroke.large
	stroke.Parent = text
	return text, stroke
end

local function sound(spec: any): Sound?
	if spec.id == "" then
		return nil
	end
	local result = Instance.new("Sound")
	result.SoundId = spec.id
	result.Volume = spec.volume
	result.SoundGroup = Sfx.group() -- the Settings' SFX switch
	result.Parent = SoundService
	return result
end

local function build(): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "ClickFeedback"
	gui.ResetOnSpawn = false
	-- Same coordinates as InputObject.Position (below the top bar).
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = 20

	for index = 1, EFFECTS.gainPool do
		local text, stroke = outlinedText("Gain" .. index, EFFECTS.gainTextSize, Theme.colors.white)
		text.AnchorPoint = Vector2.new(0.5, 0.5)
		text.Visible = false
		text.Parent = gui
		local piece: Piece = { object = text, stroke = stroke, tweens = {} }
		table.insert(gains, piece)
	end

	for index = 1, EFFECTS.sparkPool do
		local spark = Instance.new("Frame")
		spark.Name = "Spark" .. index
		spark.AnchorPoint = Vector2.new(0.5, 0.5)
		spark.BorderSizePixel = 0
		spark.Visible = false
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.3, 0)
		corner.Parent = spark
		spark.Parent = gui
		local piece: Piece = { object = spark, stroke = nil, tweens = {} }
		table.insert(sparks, piece)
	end

	clickSound = sound(Theme.sounds.click)
	return gui
end

local function burst(position: Vector2)
	local info = TweenInfo.new(EFFECTS.sparkDuration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _ = 1, EFFECTS.sparksPerClick do
		local piece = sparks[nextSpark]
		nextSpark = nextSpark % #sparks + 1
		stop(piece.tweens)
		local spark = piece.object
		local angle = random:NextNumber(0, 2 * math.pi)
		local distance = EFFECTS.sparkDistance * random:NextNumber(0.6, 1)
		spark.BackgroundColor3 = SPARK_COLORS[random:NextInteger(1, #SPARK_COLORS)]
		spark.BackgroundTransparency = 0
		spark.Size = UDim2.fromOffset(EFFECTS.sparkSize, EFFECTS.sparkSize)
		spark.Position = UDim2.fromOffset(position.X, position.Y)
		spark.Rotation = random:NextNumber(0, 90)
		spark.Visible = true
		play(piece.tweens, spark, info, {
			Position = UDim2.fromOffset(position.X + math.cos(angle) * distance, position.Y + math.sin(angle) * distance),
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(2, 2),
		})
	end
end

function ClickFeedback.gain(position: Vector2, amount: BigNum.BigNum, silent: boolean?)
	local piece = gains[nextGain]
	nextGain = nextGain % #gains + 1
	stop(piece.tweens)

	local text = piece.object :: TextLabel
	local start = UDim2.fromOffset(position.X + random:NextInteger(-12, 12), position.Y - 10)
	text.Text = "+" .. NumberFormat.short(amount)
	text.Position = start
	text.TextTransparency = 0
	text.Rotation = random:NextNumber(-8, 8)
	text.Visible = true
	local info = TweenInfo.new(EFFECTS.gainDuration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	play(piece.tweens, text, info, {
		Position = start - UDim2.fromOffset(0, EFFECTS.gainRise),
		TextTransparency = 1,
	})
	if piece.stroke then
		piece.stroke.Transparency = 0
		play(piece.tweens, piece.stroke, info, { Transparency = 1 })
	end

	burst(position)

	local now = os.clock()
	if not silent and clickSound and now - lastClickSound >= Theme.sounds.click.minInterval then
		lastClickSound = now
		clickSound.PlaybackSpeed = random:NextNumber(0.95, 1.1)
		clickSound:Play()
	end
end

-- A random point of the auto-click area on a screen of that size.
function ClickFeedback.spot(size: Vector2): Vector2
	local area = EFFECTS.autoArea
	return Vector2.new(
		random:NextNumber(area.Min.X, area.Max.X) * size.X,
		random:NextNumber(area.Min.Y, area.Max.Y) * size.Y
	)
end

function ClickFeedback.autoClick(amount: BigNum.BigNum)
	ClickFeedback.gain(ClickFeedback.spot(screen.AbsoluteSize), amount, not EFFECTS.autoSound)
end

function ClickFeedback.init()
	screen = build()
	screen.Parent = (Players.LocalPlayer :: Player):FindFirstChildOfClass("PlayerGui")
end

return ClickFeedback

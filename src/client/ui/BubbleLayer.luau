--!strict
--[[
	Power bubbles on screen (approved design, canvas boards 7 and 8): round,
	translucent, coloured and sized by multiplier, floating a little, blinking
	before they vanish; popping them bursts into a ring and sparks with a big
	"+N". Looks only: it never decides when a bubble exists or what it gives.

	  BubbleLayer.add(id, multiplier, lifetime, now)
	  BubbleLayer.onPress(handler)        handler(id, multiplier) on a click
	  BubbleLayer.pop(id, gainText)       the popping effect; removes it
	  BubbleLayer.remove(id) / clear()
	  BubbleLayer.update(now)             floating, blinking, expiry

	A bubble is a button, so clicking it is never also a click in the world.
	Looks and places are in Theme.bubbles, texts in Labels.bubble.
]]

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Sfx = require(script.Parent.Sfx)
local TweenService = game:GetService("TweenService")

local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)

local LOOK = Theme.bubbles
local SPARK_COLORS = { Theme.colors.gold, Theme.colors.cyan, Theme.colors.magenta, Theme.colors.white }

type Fading = { object: Instance, property: string, base: number }

type Bubble = {
	id: number,
	multiplier: number,
	holder: Frame,
	button: TextButton,
	scale: UIScale,
	spot: Vector2, -- screen fractions
	phase: number,
	expiresAt: number,
	fading: { Fading },
}

local BubbleLayer = {}

local screen: ScreenGui? = nil
local bubbles: { [number]: Bubble } = {}
local handlers: { (id: number, multiplier: number) -> () } = {}
local screenScale = 1
local sound: Sound? = nil
local random = Random.new()

local function styleOf(multiplier: number): Theme.BubbleStyle
	return LOOK.styles[multiplier] or LOOK.styles[2]
end

local function circle(name: string, size: number, color: Color3, transparency: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromOffset(size, size)
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = transparency
	frame.BorderSizePixel = 0
	Widgets.corner(frame, UDim.new(0.5, 0))
	return frame
end

-- A spot of the zones as far as possible from the other bubbles (screen
-- fractions, compared on the reference screen).
local function chooseSpot(): Vector2
	local best, bestDistance = Vector2.new(0.32, 0.4), -1
	for _ = 1, 12 do
		local zone = LOOK.zones[random:NextInteger(1, #LOOK.zones)]
		local spot = Vector2.new(random:NextNumber(zone.Min.X, zone.Max.X), random:NextNumber(zone.Min.Y, zone.Max.Y))
		local nearest = math.huge
		for _, other in bubbles do
			local apart = ((spot - other.spot) * Theme.referenceSize).Magnitude
			nearest = math.min(nearest, apart)
		end
		if nearest > bestDistance then
			best, bestDistance = spot, nearest
		end
		if nearest > 150 then
			break
		end
	end
	return best
end

function BubbleLayer.build(): ScreenGui
	table.clear(bubbles)
	local gui = Instance.new("ScreenGui")
	gui.Name = "Bubbles"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 30 -- over the HUD and click effects, under panels
	screen = gui
	Widgets.autoScale(gui, function(s: number)
		screenScale = math.max(LOOK.minScale, s)
		for _, bubble in bubbles do
			bubble.scale.Scale = screenScale
		end
	end)
	return gui
end

function BubbleLayer.remove(id: number)
	local bubble = bubbles[id]
	if bubble then
		bubbles[id] = nil
		bubble.holder:Destroy()
	end
end

function BubbleLayer.clear()
	for id in bubbles do
		BubbleLayer.remove(id)
	end
end

local function press(id: number)
	local bubble = bubbles[id]
	if bubble then
		for _, handler in handlers do
			handler(id, bubble.multiplier)
		end
	end
end

-- Exposed for tests: what a click on the bubble does.
BubbleLayer.press = press

function BubbleLayer.onPress(handler: (id: number, multiplier: number) -> ())
	table.insert(handlers, handler)
end

function BubbleLayer.add(id: number, multiplier: number, lifetime: number, now: number)
	local gui = screen
	assert(gui, "BubbleLayer.add before it was built")
	BubbleLayer.remove(id)
	local style = styleOf(multiplier)
	local spot = chooseSpot()

	local holder = Instance.new("Frame")
	holder.Name = `Bubble{id}`
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(spot.X, spot.Y)
	holder.Size = UDim2.fromOffset(style.size, style.size)
	holder.BackgroundTransparency = 1
	local scale = Instance.new("UIScale")
	scale.Scale = screenScale
	scale.Parent = holder
	local fading: { Fading } = {}
	local function fades(object: Instance, property: string, base: number)
		table.insert(fading, { object = object, property = property, base = base })
	end

	if style.glow then
		local glow = circle("Glow", style.size + 24, style.glow, 0.5)
		glow.Parent = holder
		fades(glow, "BackgroundTransparency", 0.5)
	end

	local button = Instance.new("TextButton")
	button.Name = "Button"
	button.Text = ""
	button.AutoButtonColor = false
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = UDim2.fromScale(0.5, 0.5)
	button.Size = UDim2.fromScale(1, 1)
	button.BackgroundColor3 = style.color
	button.BackgroundTransparency = LOOK.transparency
	button.ZIndex = 2
	Widgets.corner(button, UDim.new(0.5, 0))
	local edge = Instance.new("UIStroke")
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Color = Theme.colors.ink
	edge.Thickness = 5
	edge.Parent = button
	button.Parent = holder
	fades(button, "BackgroundTransparency", LOOK.transparency)
	fades(edge, "Transparency", 0)

	local shine = circle("Shine", 0, Theme.colors.white, 0.2)
	shine.Position = UDim2.fromScale(0.32, 0.2)
	shine.Size = UDim2.fromScale(0.3, 0.19)
	shine.Rotation = -28
	shine.ZIndex = 3
	shine.Parent = button
	fades(shine, "BackgroundTransparency", 0.2)

	local text = Widgets.text({
		name = "Multiplier",
		text = string.format(Labels.bubble.multiplier, tostring(multiplier)),
		size = style.textSize,
		stroke = Theme.stroke.large,
	})
	text.AnchorPoint = Vector2.new(0.5, 0.5)
	text.Position = UDim2.fromScale(0.5, 0.5)
	text.ZIndex = 4
	text.Parent = button
	fades(text, "TextTransparency", 0)
	local textStroke = text:FindFirstChildOfClass("UIStroke")
	if textStroke then
		fades(textStroke, "Transparency", 0)
	end

	-- On press, not on release: it bursts the moment it is touched.
	button.MouseButton1Down:Connect(function()
		press(id)
	end)

	holder.Parent = gui
	bubbles[id] = {
		id = id,
		multiplier = multiplier,
		holder = holder,
		button = button,
		scale = scale,
		spot = spot,
		phase = random:NextNumber(0, 2 * math.pi),
		expiresAt = now + lifetime,
		fading = fading,
	}
end

function BubbleLayer.update(now: number)
	for id, bubble in bubbles do
		local left = bubble.expiresAt - now
		if left <= 0 then
			BubbleLayer.remove(id)
			continue
		end
		local lift = math.sin(now * LOOK.floatSpeed + bubble.phase) * LOOK.floatHeight
		bubble.holder.Position = UDim2.new(bubble.spot.X, 0, bubble.spot.Y, lift)
		local faded = left < LOOK.blinkFrom and (left % LOOK.blinkPeriod) < LOOK.blinkPeriod / 2
		for _, entry in bubble.fading do
			(entry.object :: any)[entry.property] = if faded then entry.base + (1 - entry.base) * 0.65 else entry.base
		end
	end
end

function BubbleLayer.pop(id: number, gainText: string)
	local gui, bubble = screen, bubbles[id]
	if not gui or not bubble then
		return
	end
	local style = styleOf(bubble.multiplier)
	local center = bubble.holder.Position
	local size = style.size * screenScale
	BubbleLayer.remove(id)

	local ring = circle("PopRing", size * 0.8, style.color, 1)
	ring.Position = center
	local ringStroke = Instance.new("UIStroke")
	ringStroke.Color = style.color
	ringStroke.Thickness = 8
	ringStroke.Parent = ring
	ring.Parent = gui
	local burst = TweenInfo.new(LOOK.popDuration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(ring, burst, { Size = UDim2.fromOffset(size * 1.5, size * 1.5) }):Play()
	TweenService:Create(ringStroke, burst, { Transparency = 1, Thickness = 2 }):Play()
	Debris:AddItem(ring, LOOK.popDuration)

	for index = 1, LOOK.popSparks do
		local spark = circle("PopSpark", 14 * screenScale, SPARK_COLORS[(index - 1) % #SPARK_COLORS + 1], 0)
		spark.Position = center
		spark.Parent = gui
		local angle = (index / LOOK.popSparks) * 2 * math.pi + random:NextNumber(-0.3, 0.3)
		local reach = size * random:NextNumber(0.7, 1.05)
		TweenService:Create(spark, burst, {
			Position = center + UDim2.fromOffset(math.cos(angle) * reach, math.sin(angle) * reach),
			BackgroundTransparency = 1,
		}):Play()
		Debris:AddItem(spark, LOOK.popDuration)
	end

	local gain = Widgets.text({
		name = "PopGain",
		text = gainText,
		size = math.floor(LOOK.gainTextSize * screenScale),
		color = Theme.colors.gold,
		stroke = Theme.stroke.large,
	})
	gain.AnchorPoint = Vector2.new(0.5, 0.5)
	gain.Position = center
	gain.ZIndex = 5
	gain.Parent = gui
	local rise = TweenInfo.new(LOOK.gainDuration, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	TweenService:Create(gain, rise, { Position = center - UDim2.fromOffset(0, LOOK.gainRise), TextTransparency = 1 }):Play()
	local gainStroke = gain:FindFirstChildOfClass("UIStroke")
	if gainStroke then
		TweenService:Create(gainStroke, rise, { Transparency = 1 }):Play()
	end
	Debris:AddItem(gain, LOOK.gainDuration)

	if sound then
		sound:Play()
	end
end

function BubbleLayer.init()
	local gui = BubbleLayer.build()
	gui.Parent = (Players.LocalPlayer :: Player):FindFirstChildOfClass("PlayerGui")
	local spec = Theme.sounds.bubblePop
	if spec.id ~= "" then
		local result = Instance.new("Sound")
		result.SoundId = spec.id
		result.Volume = spec.volume
		result.PlaybackSpeed = spec.speed
		result.SoundGroup = Sfx.group() -- the Settings' SFX switch
		result.Parent = SoundService
		sound = result
	end
end

return BubbleLayer

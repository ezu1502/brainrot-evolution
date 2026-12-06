--!strict
--[[
	The building blocks of the HUD, written once: outlined text, icon, square
	tile, counter pill, button (with an optional chip), small chip button and
	badge. Each one only builds Instances from what it is given and Theme; none
	knows where it is placed or what it does.

	Icons: { emoji = "🏆" } (provisional) or { image = "rbxassetid://..." }.
	Every button gets a small press animation; actions are connected elsewhere.
]]

local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent.Theme)

export type Icon = { emoji: string?, image: string? }
export type Chip = { text: string, color: Color3, width: number? }

local Widgets = {}

local WHITE = Color3.new(1, 1, 1)
local PRESS = TweenInfo.new(0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

function Widgets.corner(object: GuiObject, radius: UDim)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = object
end

-- The ink outline around a panel or button.
function Widgets.border(object: GuiObject, thickness: number)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = Theme.colors.ink
	stroke.Thickness = thickness
	stroke.Parent = object
end

-- A darker band at the bottom (depth = fraction of the height): the "3D" lip.
function Widgets.shade(object: GuiObject, depth: number)
	local dark = Color3.new(0.82, 0.82, 0.82)
	local edge = math.clamp(1 - depth, 0, 0.998)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, WHITE),
		ColorSequenceKeypoint.new(edge, WHITE),
		ColorSequenceKeypoint.new(edge + 0.001, dark),
		ColorSequenceKeypoint.new(1, dark),
	})
	gradient.Parent = object
end

function Widgets.padding(object: GuiObject, left: number, right: number, top: number?, bottom: number?)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, left)
	padding.PaddingRight = UDim.new(0, right)
	padding.PaddingTop = UDim.new(0, top or 0)
	padding.PaddingBottom = UDim.new(0, bottom or 0)
	padding.Parent = object
end

function Widgets.list(object: GuiObject, direction: Enum.FillDirection, gap: number): UIListLayout
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = direction
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, gap)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Parent = object
	return layout
end

-- An invisible frame that sizes itself to its contents.
function Widgets.group(name: string): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.AutomaticSize = Enum.AutomaticSize.XY
	frame.Size = UDim2.new()
	return frame
end

export type TextProps = {
	name: string,
	text: string,
	size: number,
	color: Color3?,
	bold: boolean?, -- the lighter caption font
	stroke: number?, -- ink outline thickness
}

function Widgets.text(props: TextProps): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = props.name
	label.Text = props.text
	label.BackgroundTransparency = 1
	label.Font = if props.bold then Theme.fontBold else Theme.font
	label.TextSize = props.size
	label.TextColor3 = props.color or WHITE
	label.AutomaticSize = Enum.AutomaticSize.XY
	label.Size = UDim2.new()
	if props.stroke then
		local stroke = Instance.new("UIStroke")
		stroke.Color = Theme.colors.ink
		stroke.Thickness = props.stroke
		stroke.Parent = label
	end
	return label
end

function Widgets.icon(icon: Icon, size: number): GuiObject
	if icon.image then
		local image = Instance.new("ImageLabel")
		image.Name = "Icon"
		image.Image = icon.image
		image.BackgroundTransparency = 1
		image.Size = UDim2.fromOffset(size, size)
		image.ScaleType = Enum.ScaleType.Fit
		return image
	end
	local glyph = Instance.new("TextLabel")
	glyph.Name = "Icon"
	glyph.Text = icon.emoji or ""
	glyph.BackgroundTransparency = 1
	glyph.Font = Theme.font
	glyph.TextSize = math.floor(size * 0.85)
	glyph.Size = UDim2.fromOffset(size, size)
	return glyph
end

-- Shrinks a little while held down: the feel of a button.
function Widgets.pressable(button: GuiButton)
	local scale = Instance.new("UIScale")
	scale.Name = "Press"
	scale.Parent = button
	local function to(value: number)
		TweenService:Create(scale, PRESS, { Scale = value }):Play()
	end
	button.MouseButton1Down:Connect(function()
		to(0.92)
	end)
	button.MouseButton1Up:Connect(function()
		to(1)
	end)
	button.MouseLeave:Connect(function()
		to(1)
	end)
end

local function baseButton(name: string, size: Vector2, color: Color3): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.Text = ""
	button.AutoButtonColor = false
	button.Size = UDim2.fromOffset(size.X, size.Y)
	button.BackgroundColor3 = color
	return button
end

export type TileProps = { name: string, size: number, color: Color3, icon: Icon, caption: string }

-- Square menu button: icon over a caption.
function Widgets.tile(props: TileProps): TextButton
	local size = props.size
	local tile = baseButton(props.name, Vector2.new(size, size), props.color)
	Widgets.corner(tile, UDim.new(0, math.round(size * 0.19)))
	Widgets.border(tile, 5)
	Widgets.shade(tile, 8 / size)

	local content = Instance.new("Frame")
	content.Name = "Content"
	content.BackgroundTransparency = 1
	content.Size = UDim2.fromScale(1, 1)
	content.Parent = tile
	Widgets.list(content, Enum.FillDirection.Vertical, 0)

	local icon = Widgets.icon(props.icon, math.floor(size * 0.44))
	icon.LayoutOrder = 1
	icon.Parent = content
	local caption = Widgets.text({ name = "Caption", text = props.caption, size = 14, stroke = Theme.stroke.caption })
	caption.LayoutOrder = 2
	caption.Parent = content

	Widgets.pressable(tile)
	return tile
end

-- Small dark label stuck to a corner of its parent (e.g. "37%" on a tile).
function Widgets.badge(parent: GuiObject, text: string): TextLabel
	local badge = Widgets.text({ name = "Badge", text = text, size = 14, color = Theme.colors.gold })
	badge.AnchorPoint = Vector2.new(1, 0)
	badge.Position = UDim2.new(1, 10, 0, -12)
	badge.BackgroundColor3 = Theme.colors.ink
	badge.BackgroundTransparency = 0
	badge.ZIndex = 3
	Widgets.corner(badge, UDim.new(0, 10))
	Widgets.padding(badge, 7, 7, 3, 3)
	badge.Parent = parent
	return badge
end

export type PillProps = { name: string, icon: Icon, color: Color3, value: string, caption: string, captionColor: Color3 }

-- Counter on a dark pill: coloured round icon, value and caption. Returns
-- the pill and its value label.
function Widgets.pill(props: PillProps): (Frame, TextLabel)
	local pill = Instance.new("Frame")
	pill.Name = props.name
	pill.Active = true -- a click on it is not a click in the world
	pill.BackgroundColor3 = Theme.colors.ink
	pill.BackgroundTransparency = Theme.panelTransparency
	pill.AutomaticSize = Enum.AutomaticSize.X
	pill.Size = UDim2.fromOffset(0, 64)
	Widgets.corner(pill, UDim.new(0.5, 0))
	Widgets.border(pill, 4)
	Widgets.padding(pill, 8, 18)
	local layout = Widgets.list(pill, Enum.FillDirection.Horizontal, 10)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Left

	local disc = Instance.new("Frame")
	disc.Name = "Disc"
	disc.LayoutOrder = 1
	disc.Size = UDim2.fromOffset(46, 46)
	disc.BackgroundColor3 = props.color
	Widgets.corner(disc, UDim.new(0.5, 0))
	Widgets.border(disc, 3)
	local icon = Widgets.icon(props.icon, 30)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.Parent = disc
	disc.Parent = pill

	local column = Widgets.group("Column")
	column.LayoutOrder = 2
	local columnLayout = Widgets.list(column, Enum.FillDirection.Vertical, 0)
	columnLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	column.Parent = pill
	local value = Widgets.text({ name = "Value", text = props.value, size = 26, stroke = Theme.stroke.small })
	value.LayoutOrder = 1
	value.Parent = column
	local caption = Widgets.text({ name = "Caption", text = props.caption, size = 13, color = props.captionColor, bold = true })
	caption.LayoutOrder = 2
	caption.Parent = column

	return pill, value
end

export type ButtonProps = {
	name: string,
	size: Vector2,
	color: Color3,
	text: string,
	textSize: number,
	radius: number,
	border: number,
	icon: Icon?,
	chip: Chip?, -- a dark chip at the right end (price, ON/OFF)
}

-- Wide button: optional icon, text, optional chip. Returns the button, the
-- chip's label (when there is one) and the text label.
function Widgets.button(props: ButtonProps): (TextButton, TextLabel?, TextLabel)
	local button = baseButton(props.name, props.size, props.color)
	Widgets.corner(button, UDim.new(0, props.radius))
	Widgets.border(button, props.border)
	Widgets.shade(button, 6 / props.size.Y)
	Widgets.padding(button, 10, 8)
	local layout = Widgets.list(button, Enum.FillDirection.Horizontal, 8)

	if props.icon then
		local icon = Widgets.icon(props.icon, 28)
		icon.LayoutOrder = 1
		icon.Parent = button
	end
	local label = Widgets.text({ name = "Text", text = props.text, size = props.textSize, stroke = Theme.stroke.small })
	label.LayoutOrder = 2
	label.Parent = button

	local chipLabel: TextLabel? = nil
	local chip = props.chip
	if chip then
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
		-- The text takes the room left, so the chip sits at the right end.
		label.TextXAlignment = Enum.TextXAlignment.Left
		local fill = Instance.new("UIFlexItem")
		fill.FlexMode = Enum.UIFlexMode.Fill
		fill.Parent = label

		local box = Instance.new("Frame")
		box.Name = "Chip"
		box.LayoutOrder = 3
		box.BackgroundColor3 = Theme.colors.ink
		if chip.width then
			box.Size = UDim2.fromOffset(chip.width, 26)
		else
			box.AutomaticSize = Enum.AutomaticSize.X
			box.Size = UDim2.fromOffset(0, 26)
			Widgets.padding(box, 9, 9)
		end
		Widgets.corner(box, UDim.new(0.5, 0))
		Widgets.list(box, Enum.FillDirection.Horizontal, 0)
		local chipText = Widgets.text({ name = "Text", text = chip.text, size = 13, color = chip.color })
		chipText.Parent = box
		box.Parent = button
		chipLabel = chipText
	end

	Widgets.pressable(button)
	return button, chipLabel, label
end

-- Small dark rounded button with a caption, a value and an arrow, e.g.
-- "Multiplicador x1 >". Returns the button and its value label. (Gotham has
-- no arrow glyphs such as ▸: they show as boxes.)
function Widgets.chipButton(name: string, caption: string, value: string): (TextButton, TextLabel)
	local button = Instance.new("TextButton")
	button.Name = name
	button.Text = ""
	button.AutoButtonColor = false
	button.BackgroundColor3 = Theme.colors.ink
	button.BackgroundTransparency = 0.2
	button.AutomaticSize = Enum.AutomaticSize.X
	button.Size = UDim2.fromOffset(0, 26)
	Widgets.corner(button, UDim.new(0.5, 0))
	Widgets.padding(button, 12, 12)
	Widgets.list(button, Enum.FillDirection.Horizontal, 6)

	local captionLabel = Widgets.text({ name = "Caption", text = caption, size = 13, color = Theme.colors.paleGold, bold = true })
	captionLabel.LayoutOrder = 1
	captionLabel.Parent = button
	local valueLabel = Widgets.text({ name = "Value", text = value, size = 13, color = Theme.colors.paleGold, bold = true })
	valueLabel.LayoutOrder = 2
	valueLabel.Parent = button
	local arrow = Widgets.text({ name = "Arrow", text = ">", size = 13, bold = true })
	arrow.LayoutOrder = 3
	arrow.Parent = button

	Widgets.pressable(button)
	return button, valueLabel
end

-- Calls apply(scale) now and whenever the screen changes size: 1 on the
-- reference screen (Theme.referenceSize) or larger, less on smaller screens.
function Widgets.autoScale(gui: ScreenGui, apply: (scale: number) -> ())
	local function update()
		local size = gui.AbsoluteSize
		if size.X <= 0 or size.Y <= 0 then
			return
		end
		local reference = Theme.referenceSize
		apply(math.min(1, size.X / reference.X, size.Y / reference.Y))
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
	update()
end

export type PanelProps = { name: string, title: string, color: Color3, width: number }

-- A window: coloured header with the title and a round close button, over a
-- body that grows with its contents (a vertical list). Returns the window,
-- its body (put the contents there) and the close button. Showing it, the
-- backdrop and closing are PanelHost's.
function Widgets.panel(props: PanelProps): (Frame, Frame, TextButton)
	local radius = UDim.new(0, 28)
	local panel = Instance.new("Frame")
	panel.Name = props.name
	panel.Active = true -- clicks on the window never reach the world or the backdrop
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(props.width, 0)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.BackgroundColor3 = Theme.colors.cream
	Widgets.corner(panel, radius)
	Widgets.border(panel, 7)
	local layout = Widgets.list(panel, Enum.FillDirection.Vertical, 0)
	layout.VerticalAlignment = Enum.VerticalAlignment.Top

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.LayoutOrder = 1
	header.Size = UDim2.new(1, 0, 0, 74)
	header.BackgroundColor3 = props.color
	Widgets.corner(header, radius)
	header.Parent = panel
	-- Squares the header's lower corners, and draws the ink line under it.
	local square = Instance.new("Frame")
	square.Name = "Square"
	square.AnchorPoint = Vector2.new(0, 1)
	square.Position = UDim2.fromScale(0, 1)
	square.Size = UDim2.fromScale(1, 0.5)
	square.BackgroundColor3 = props.color
	square.BorderSizePixel = 0
	square.Parent = header
	local rule = Instance.new("Frame")
	rule.Name = "Rule"
	rule.AnchorPoint = Vector2.new(0, 1)
	rule.Position = UDim2.fromScale(0, 1)
	rule.Size = UDim2.new(1, 0, 0, 6)
	rule.BackgroundColor3 = Theme.colors.ink
	rule.BorderSizePixel = 0
	rule.ZIndex = 2
	rule.Parent = header

	local title = Widgets.text({ name = "Title", text = props.title, size = 40, stroke = Theme.stroke.large })
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.new(0.5, 0, 0.5, -3)
	title.ZIndex = 2
	title.Parent = header

	local close = Instance.new("TextButton")
	close.Name = "Close"
	close.AutoButtonColor = false
	close.AnchorPoint = Vector2.new(0.5, 0.5)
	close.Position = UDim2.new(1, -7, 0, 7)
	close.Size = UDim2.fromOffset(54, 54)
	close.BackgroundColor3 = Theme.colors.tomato
	close.Font = Theme.font
	close.Text = "X"
	close.TextSize = 26
	close.TextColor3 = WHITE
	close.ZIndex = 3
	Widgets.corner(close, UDim.new(0.5, 0))
	Widgets.border(close, 5)
	Widgets.shade(close, 6 / 54)
	Widgets.pressable(close)
	close.Parent = header

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.LayoutOrder = 2
	body.BackgroundTransparency = 1
	body.Size = UDim2.fromScale(1, 0)
	body.AutomaticSize = Enum.AutomaticSize.Y
	Widgets.padding(body, 28, 28, 20, 26)
	local bodyLayout = Widgets.list(body, Enum.FillDirection.Vertical, 18)
	bodyLayout.VerticalAlignment = Enum.VerticalAlignment.Top
	body.Parent = panel

	return panel, body, close
end

-- White card with a caption over "before > after", e.g. "x1 > x2". Returns
-- the card and its before and after labels.
function Widgets.compareCard(name: string, caption: string, width: number): (Frame, TextLabel, TextLabel)
	local card = Instance.new("Frame")
	card.Name = name
	card.BackgroundColor3 = WHITE
	card.Size = UDim2.fromOffset(width, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	Widgets.corner(card, UDim.new(0, 18))
	Widgets.border(card, 5)
	Widgets.padding(card, 14, 14, 12, 12)
	Widgets.list(card, Enum.FillDirection.Vertical, 4)

	local captionLabel = Widgets.text({ name = "Caption", text = caption, size = 15, color = Theme.colors.muted, bold = true })
	captionLabel.LayoutOrder = 1
	captionLabel.Parent = card
	local row = Widgets.group("Values")
	row.LayoutOrder = 2
	Widgets.list(row, Enum.FillDirection.Horizontal, 10)
	row.Parent = card
	local before = Widgets.text({ name = "Before", text = "", size = 34, color = Theme.colors.ink })
	before.LayoutOrder = 1
	before.Parent = row
	-- Gotham has no arrow glyph (→ shows as a box).
	local arrow = Widgets.text({ name = "Arrow", text = ">", size = 34, color = Theme.colors.magenta })
	arrow.LayoutOrder = 2
	arrow.Parent = row
	local after = Widgets.text({ name = "After", text = "", size = 34, color = Theme.colors.magenta })
	after.LayoutOrder = 3
	after.Parent = row
	return card, before, after
end

-- Rounded dark bar with a coloured fill. Returns the bar and the fill: set
-- fill.Size = UDim2.fromScale(fraction, 1).
function Widgets.progressBar(name: string, size: Vector2, color: Color3): (Frame, Frame)
	local bar = Instance.new("Frame")
	bar.Name = name
	bar.Size = UDim2.fromOffset(size.X, size.Y)
	bar.BackgroundColor3 = Theme.colors.ink
	Widgets.corner(bar, UDim.new(0.5, 0))
	Widgets.padding(bar, 5, 5, 5, 5)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = color
	Widgets.corner(fill, UDim.new(0.5, 0))
	Widgets.shade(fill, 0.18)
	fill.Parent = bar
	return bar, fill
end

return table.freeze(Widgets)

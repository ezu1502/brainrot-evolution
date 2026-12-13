--!strict
--[[
	The TRAILS panel (Phase 7; no board: in the style of the other panels).
	It only draws a TrailsView screen and reports presses; the feature
	(client/features/Trailing) asks the server.

	Top: the trail worn and its bonuses. Below, a card per trail, grouped by
	world (then the special ones owned): its colours, name, "x1.2 Power -
	x1.05 Title Luck" and one button: BUY with the price (grey without the
	Trophies), EQUIP, or EQUIPPED (a press takes it off).

	  TrailsPanel.render(screen) / open() / isOpen()
	  TrailsPanel.on(action, callback)   "buy"(id), "equip"(id), "unequip"()
	  TrailsPanel.press(action, ...)     (tests) runs a press
	  TrailsPanel.colorsOf(id) -> ColorSequence   a trail's colours (also for
	                                   the ribbon behind the character)
	  TrailsPanel.texts() -> { [string]: string }   (tests) what is drawn

	Looks in Theme.trails, texts in Labels.trails.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NumberFormat = require(ReplicatedStorage.Shared.core.NumberFormat)
local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local TrailsView = require(script.Parent.Parent.state.TrailsView)
local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)
local PanelHost = require(script.Parent.PanelHost)

local LOOK = Theme.trails
local TEXT = Labels.trails
local INK = Theme.colors.ink

local TrailsPanel = {}

local listeners: { [string]: { (...any) -> () } } = {}
local window: Frame? = nil
local parts: any = {}

local function emit(action: string, ...: any)
	for _, callback in listeners[action] or {} do
		callback(...)
	end
end

function TrailsPanel.on(action: string, callback: (...any) -> ())
	listeners[action] = listeners[action] or {}
	table.insert(listeners[action], callback)
end

function TrailsPanel.press(action: string, ...: any)
	emit(action, ...)
end

local function short(value: number): string
	return NumberFormat.short(BigNum.fromNumber(value))
end

function TrailsPanel.colorsOf(id: string): ColorSequence
	if (LOOK.rainbow :: { [string]: boolean })[id] then
		return ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex("FF3D7F")),
			ColorSequenceKeypoint.new(0.25, Color3.fromHex("FFB400")),
			ColorSequenceKeypoint.new(0.5, Color3.fromHex("2FBF71")),
			ColorSequenceKeypoint.new(0.75, Color3.fromHex("3D8BFF")),
			ColorSequenceKeypoint.new(1, Color3.fromHex("A64DFF")),
		})
	end
	local pair = (LOOK.colors :: { [string]: { Color3 } })[id] or LOOK.fallback
	return ColorSequence.new(pair[1], pair[2])
end

local function swatch(id: string, size: number, order: number, parent: Instance)
	local box = Instance.new("Frame")
	box.Name = "Swatch"
	box.LayoutOrder = order
	box.Size = UDim2.fromOffset(size, size)
	box.BackgroundColor3 = Theme.colors.white
	Widgets.corner(box, UDim.new(0, 14))
	Widgets.border(box, 3)
	local gradient = Instance.new("UIGradient")
	gradient.Color = TrailsPanel.colorsOf(id)
	gradient.Rotation = 45
	gradient.Parent = box
	box.Parent = parent
end

local function label(name: string, value: string, size: number, color: Color3, order: number, parent: Instance, bold: boolean?): TextLabel
	local text = Widgets.text({ name = name, text = value, size = size, color = color, bold = bold })
	text.LayoutOrder = order
	text.Parent = parent
	return text
end

-- Cards ------------------------------------------------------------------------------

local function card(entry: TrailsView.Card, order: number): Frame
	local made = Instance.new("Frame")
	made.Name = entry.id
	made.LayoutOrder = order
	made.BackgroundColor3 = Theme.colors.white
	made.Size = UDim2.new(1, -12, 0, LOOK.cardHeight)
	Widgets.corner(made, UDim.new(0, 16))
	Widgets.border(made, 4)
	Widgets.padding(made, 10, 12)
	local layout = Widgets.list(made, Enum.FillDirection.Horizontal, 14)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	swatch(entry.id, LOOK.cardHeight - 22, 1, made)

	local info = Instance.new("Frame")
	info.Name = "Info"
	info.LayoutOrder = 2
	info.BackgroundTransparency = 1
	info.AutomaticSize = Enum.AutomaticSize.Y
	info.Size = UDim2.fromOffset(0, 0)
	local fill = Instance.new("UIFlexItem")
	fill.FlexMode = Enum.UIFlexMode.Fill
	fill.Parent = info
	local infoLayout = Widgets.list(info, Enum.FillDirection.Vertical, 4)
	infoLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	label("Name", entry.name, 19, INK, 1, info)
	label("Bonus", string.format(TEXT.bonus, short(entry.multiplier), short(entry.titleLuck)), 13, Theme.colors.muted, 2, info, true)
	info.Parent = made

	local caption: string, color: Color3, chip: string?
	local action: () -> ()
	if entry.equipped then
		caption, color, action = TEXT.equipped, LOOK.equipped, function()
			emit("unequip")
		end
	elseif entry.owned then
		caption, color, action = TEXT.equip, LOOK.equip, function()
			emit("equip", entry.id)
		end
	else
		caption = TEXT.buy
		color = if entry.affordable then LOOK.buy else LOOK.buyOff
		chip = if entry.price then `🏆 {NumberFormat.short(entry.price)}` else nil
		action = function()
			emit("buy", entry.id)
		end
	end
	local button = Widgets.button({
		name = "Action",
		size = Vector2.new(if chip then 210 else 150, 48),
		color = color,
		text = caption,
		textSize = 16,
		radius = 14,
		border = 4,
		chip = if chip then { text = chip, color = Theme.colors.paleGold } else nil,
	})
	button.LayoutOrder = 3
	button.Activated:Connect(function()
		action()
	end)
	button.Parent = made
	return made
end

function TrailsPanel.render(screen: TrailsView.Screen)
	local list = parts.list
	if not list then
		return
	end
	local worn = screen.worn
	if worn then
		parts.worn.Text = worn.name
		parts.wornBonus.Text = string.format(TEXT.bonus, short(worn.multiplier), short(worn.titleLuck))
	else
		parts.worn.Text = TEXT.none
		parts.wornBonus.Text = ""
	end
	parts.wornBonus.Visible = worn ~= nil
	for _, child in list:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local order = 0
	for _, group in screen.groups do
		order += 1
		local heading = if group.world then string.format(TEXT.world, group.world) else TEXT.special
		label("Heading", heading, 15, Theme.colors.muted, order, list, true)
		for _, entry in group.cards do
			order += 1
			card(entry, order).Parent = list
		end
	end
end

-- Building ---------------------------------------------------------------------------

local function build(): Frame
	local panel, body, close = Widgets.panel({ name = "TrailsPanel", title = TEXT.title, color = LOOK.header, width = LOOK.width })
	close.Activated:Connect(function()
		PanelHost.close()
	end)
	local inner = LOOK.width - 56

	local top = Instance.new("Frame")
	top.Name = "Top"
	top.LayoutOrder = 1
	top.BackgroundTransparency = 1
	top.Size = UDim2.fromOffset(inner, 0)
	top.AutomaticSize = Enum.AutomaticSize.Y
	local topLayout = Widgets.list(top, Enum.FillDirection.Vertical, 4)
	topLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	label("Hint", TEXT.wornHint, 13, Theme.colors.muted, 1, top, true)
	local worn = Widgets.text({ name = "Worn", text = TEXT.none, size = 26, color = LOOK.header, stroke = Theme.stroke.small })
	worn.LayoutOrder = 2
	worn.Parent = top
	local wornBonus = label("WornBonus", "", 14, INK, 3, top)
	label("Rule", TEXT.hint, 12, Theme.colors.muted, 4, top, true)
	top.Parent = body

	local list = Instance.new("ScrollingFrame")
	list.Name = "Cards"
	list.LayoutOrder = 2
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Size = UDim2.fromOffset(inner, LOOK.listHeight)
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollBarThickness = 6
	local layout = Widgets.list(list, Enum.FillDirection.Vertical, 10)
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	Widgets.padding(list, 4, 4, 4, 4)
	list.Parent = body

	parts = { list = list, worn = worn, wornBonus = wornBonus }
	panel.Visible = false
	return panel
end

function TrailsPanel.open()
	if window then
		PanelHost.open(window)
	end
end

function TrailsPanel.isOpen(): boolean
	return window ~= nil and PanelHost.isOpen(window :: Frame)
end

-- What is drawn, for tests: the worn trail, the headings and each card's
-- name with its button ("Trail 1=BUY", "Trail 2=EQUIPPED").
function TrailsPanel.texts(): { [string]: string }
	local rows = {}
	if parts.list then
		local children: { GuiObject } = {}
		for _, child in parts.list:GetChildren() do
			if child:IsA("GuiObject") then
				table.insert(children, child)
			end
		end
		table.sort(children, function(a: GuiObject, b: GuiObject): boolean
			return a.LayoutOrder < b.LayoutOrder
		end)
		for _, child in children do
			if child:IsA("TextLabel") then
				table.insert(rows, child.Text)
			else
				local name = child:FindFirstChild("Name", true)
				local action = child:FindFirstChild("Action")
				local caption = action and action:FindFirstChild("Text")
				local nameText = if name and name:IsA("TextLabel") then name.Text else ""
				local captionText = if caption and caption:IsA("TextLabel") then caption.Text else ""
				table.insert(rows, `{nameText}={captionText}`)
			end
		end
	end
	return {
		worn = if parts.worn then parts.worn.Text else "",
		rows = table.concat(rows, ","),
	}
end

function TrailsPanel.build(): Frame
	window = build()
	return window :: Frame
end

function TrailsPanel.init()
	TrailsPanel.build()
end

return TrailsPanel

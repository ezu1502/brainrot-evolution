--!strict
--[[
	The Upgrades panel (canvas board 18): the Trophies owned and a reminder
	that Upgrades stay after a Rebirth, then one row per Upgrade: round icon,
	name with its level, a short description, the value "now > next" and the
	button with the price in Trophies (gold: can buy; grey: not now; MAX).
	The list scrolls past Theme.upgrades.visibleRows rows.

	It only draws an UpgradesView.View and reports which button was pressed;
	what to show and what buying does are the feature's (Upgrading).

	  UpgradesPanel.render(view)
	  UpgradesPanel.open() / close() / isOpen()
	  UpgradesPanel.onBuy(callback(id))   a gold button was pressed
	  UpgradesPanel.build() -> Frame      (exposed for tests)
	  UpgradesPanel.press(id) / rows()    (for tests)

	Looks in Theme.upgrades, texts in Labels.upgrades.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NumberFormat = require(ReplicatedStorage.Shared.core.NumberFormat)
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local UpgradesView = require(script.Parent.Parent.state.UpgradesView)
local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)
local PanelHost = require(script.Parent.PanelHost)

local LOOK = Theme.upgrades
local TEXT = Labels.upgrades
local INK = Theme.colors.ink

type RowParts = {
	id: string,
	frame: Frame,
	level: TextLabel,
	now: TextLabel,
	arrow: TextLabel,
	next: TextLabel,
	button: TextButton,
	icon: GuiObject?,
	price: TextLabel,
	state: UpgradesView.State,
}

local UpgradesPanel = {}

local window: Frame? = nil
local list: ScrollingFrame? = nil
local trophiesLabel: TextLabel? = nil
local parts: { RowParts } = {}
local listeners: { (id: string) -> () } = {}

local function label(name: string, value: string, size: number, color: Color3, order: number, parent: Instance, bold: boolean?): TextLabel
	local text = Widgets.text({ name = name, text = value, size = size, color = color, bold = bold })
	text.LayoutOrder = order
	text.Parent = parent
	return text
end

local function press(row: RowParts)
	if row.state ~= "buy" then
		return
	end
	for _, listener in listeners do
		listener(row.id)
	end
end

local function buildRow(row: UpgradesView.Row, order: number, parent: Instance): RowParts
	local width = LOOK.width - 56 - 16
	local frame = Instance.new("Frame")
	frame.Name = row.id
	frame.LayoutOrder = order
	frame.Size = UDim2.fromOffset(width, LOOK.rowHeight)
	frame.BackgroundColor3 = Theme.colors.white
	Widgets.corner(frame, UDim.new(0, 16))
	Widgets.border(frame, 4)
	Widgets.padding(frame, 10, 10)
	local layout = Widgets.list(frame, Enum.FillDirection.Horizontal, 14)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Left

	-- The round icon.
	local item = (LOOK.items :: any)[row.id] or LOOK.defaultItem
	local circle = Instance.new("Frame")
	circle.Name = "Icon"
	circle.LayoutOrder = 1
	circle.Size = UDim2.fromOffset(42, 42)
	circle.BackgroundColor3 = item.color
	Widgets.corner(circle, UDim.new(0.5, 0))
	Widgets.border(circle, 3)
	local glyph = Widgets.icon({ emoji = item.emoji }, 30)
	glyph.AnchorPoint = Vector2.new(0.5, 0.5)
	glyph.Position = UDim2.fromScale(0.5, 0.5)
	glyph.Parent = circle
	circle.Parent = frame

	-- Name with the level, and the description; takes the room left.
	local column = Instance.new("Frame")
	column.Name = "Info"
	column.LayoutOrder = 2
	column.BackgroundTransparency = 1
	column.Size = UDim2.fromOffset(0, LOOK.rowHeight - 12)
	local fill = Instance.new("UIFlexItem")
	fill.FlexMode = Enum.UIFlexMode.Fill
	fill.Parent = column
	local columnLayout = Widgets.list(column, Enum.FillDirection.Vertical, 2)
	columnLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	local top = Instance.new("Frame")
	top.Name = "Top"
	top.LayoutOrder = 1
	top.BackgroundTransparency = 1
	top.AutomaticSize = Enum.AutomaticSize.XY
	top.Size = UDim2.new()
	Widgets.list(top, Enum.FillDirection.Horizontal, 8).HorizontalAlignment = Enum.HorizontalAlignment.Left
	label("Name", row.name, 17, INK, 1, top)
	local chip = Instance.new("Frame")
	chip.Name = "LevelChip"
	chip.LayoutOrder = 2
	chip.BackgroundColor3 = LOOK.levelChip
	chip.AutomaticSize = Enum.AutomaticSize.XY
	chip.Size = UDim2.new()
	Widgets.corner(chip, UDim.new(0, 8))
	Widgets.padding(chip, 7, 7, 1, 1)
	local level = label("Level", "", 12, LOOK.levelText, 1, chip)
	chip.Parent = top
	top.Parent = column
	label("Description", row.description, 12, Theme.colors.muted, 2, column, true)
	column.Parent = frame

	-- "now > next".
	local effect = Instance.new("Frame")
	effect.Name = "Effect"
	effect.LayoutOrder = 3
	effect.BackgroundTransparency = 1
	effect.Size = UDim2.fromOffset(160, LOOK.rowHeight - 12)
	Widgets.list(effect, Enum.FillDirection.Horizontal, 6)
	local now = label("Now", "", 17, INK, 1, effect)
	-- Gotham has no arrow glyphs: ">" as on the Rebirth panel.
	local arrow = label("Arrow", ">", 15, Theme.colors.muted, 2, effect)
	local nextValue = label("Next", "", 17, LOOK.nextValue, 3, effect)
	effect.Parent = frame

	-- The button with the price.
	local button, _, price = Widgets.button({
		name = "Buy",
		size = LOOK.buttonSize,
		color = LOOK.buy,
		text = "",
		textSize = 18,
		radius = 14,
		border = 4,
		icon = { emoji = "🏆" },
	})
	button.LayoutOrder = 4
	button.Parent = frame

	local built: RowParts = {
		id = row.id,
		frame = frame,
		level = level,
		now = now,
		arrow = arrow,
		next = nextValue,
		button = button,
		icon = button:FindFirstChild("Icon") :: GuiObject?,
		price = price,
		state = row.state,
	}
	button.Activated:Connect(function()
		press(built)
	end)
	frame.Parent = parent
	return built
end

local function paintRow(row: RowParts, view: UpgradesView.Row)
	row.state = view.state
	row.level.Text = string.format(TEXT.level, view.level)
	row.now.Text = view.now
	row.next.Text = view.next or ""
	row.next.Visible = view.next ~= nil
	row.arrow.Visible = view.next ~= nil
	local gold = view.state == "buy"
	row.button.BackgroundColor3 = if gold then LOOK.buy else Theme.colors.disabled
	row.price.TextColor3 = if gold then Theme.colors.white else Theme.colors.disabledText
	local stroke = row.price:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Enabled = gold
	end
	if view.price then
		row.price.Text = NumberFormat.short(view.price)
		if row.icon then
			row.icon.Visible = true
		end
	else
		row.price.Text = TEXT.max
		if row.icon then
			row.icon.Visible = false
		end
	end
end

-- Builds the rows again only when the list of Upgrades is not the same.
local function sameRows(view: UpgradesView.View): boolean
	if #parts ~= #view.rows then
		return false
	end
	for index, row in view.rows do
		if parts[index].id ~= row.id then
			return false
		end
	end
	return true
end

function UpgradesPanel.render(view: UpgradesView.View)
	local area = list
	if not area then
		return
	end
	if not sameRows(view) then
		for _, row in parts do
			row.frame:Destroy()
		end
		table.clear(parts)
		for order, row in view.rows do
			table.insert(parts, buildRow(row, order, area))
		end
	end
	for index, row in view.rows do
		paintRow(parts[index], row)
	end
	if trophiesLabel then
		trophiesLabel.Text = string.format(TEXT.trophies, NumberFormat.short(view.trophies))
	end
end

function UpgradesPanel.build(): Frame
	for _, row in parts do
		row.frame:Destroy()
	end
	table.clear(parts)
	local panel, body, close = Widgets.panel({
		name = "UpgradesPanel",
		title = TEXT.title,
		color = LOOK.header,
		width = LOOK.width,
	})
	close.Activated:Connect(function()
		PanelHost.close()
	end)
	local inner = LOOK.width - 56

	local summary = Instance.new("Frame")
	summary.Name = "Summary"
	summary.LayoutOrder = 1
	summary.BackgroundTransparency = 1
	summary.Size = UDim2.fromOffset(inner, 24)
	Widgets.list(summary, Enum.FillDirection.Horizontal, 8)
	local trophyIcon = Widgets.icon({ emoji = "🏆" }, 22)
	trophyIcon.LayoutOrder = 1
	trophyIcon.Parent = summary
	local trophies = label("Trophies", "", 17, INK, 2, summary)
	label("Note", "-  " .. TEXT.note, 13, Theme.colors.muted, 3, summary, true)
	summary.Parent = body

	local rows = LOOK.visibleRows
	local area = Instance.new("ScrollingFrame")
	area.Name = "Rows"
	area.LayoutOrder = 2
	area.BackgroundTransparency = 1
	area.BorderSizePixel = 0
	area.Size = UDim2.fromOffset(inner + 8, rows * LOOK.rowHeight + (rows - 1) * LOOK.rowGap + 16)
	area.CanvasSize = UDim2.new()
	area.AutomaticCanvasSize = Enum.AutomaticSize.Y
	area.ScrollBarThickness = 6
	area.ScrollingDirection = Enum.ScrollingDirection.Y
	local layout = Widgets.list(area, Enum.FillDirection.Vertical, LOOK.rowGap)
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	-- Room for the outlines at the edges.
	Widgets.padding(area, 6, 6, 6, 6)
	area.Parent = body

	window, list, trophiesLabel = panel, area, trophies
	panel.Visible = false
	return panel
end

function UpgradesPanel.open()
	local panel = window
	if panel then
		PanelHost.open(panel)
	end
end

function UpgradesPanel.close()
	local panel = window
	if panel and PanelHost.isOpen(panel) then
		PanelHost.close()
	end
end

function UpgradesPanel.isOpen(): boolean
	return window ~= nil and PanelHost.isOpen(window :: Frame)
end

function UpgradesPanel.onBuy(callback: (id: string) -> ())
	table.insert(listeners, callback)
end

-- What pressing a row's button does (for tests).
function UpgradesPanel.press(id: string)
	for _, row in parts do
		if row.id == id then
			press(row)
		end
	end
end

-- The rows as drawn, for tests.
function UpgradesPanel.rows(): { [string]: { level: string, now: string, next: string?, price: string, state: string, gold: boolean } }
	local result = {}
	for _, row in parts do
		result[row.id] = {
			level = row.level.Text,
			now = row.now.Text,
			next = if row.next.Visible then row.next.Text else nil,
			price = row.price.Text,
			state = row.state,
			gold = row.button.BackgroundColor3 == LOOK.buy,
		}
	end
	return result
end

-- The Trophies line as drawn (for tests).
function UpgradesPanel.trophiesText(): string
	return if trophiesLabel then trophiesLabel.Text else ""
end

function UpgradesPanel.init()
	UpgradesPanel.build()
end

return UpgradesPanel

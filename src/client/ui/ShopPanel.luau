--!strict
--[[
	The SHOP panel (Phase 9, canvas board 26). It only draws a ShopView
	screen and reports presses; client/features/Shopping buys.

	On top, with no title, the Robux part: one card per Game Pass, exclusive
	trail and paid egg (a price button, or OWNED, faded), in a list that
	scrolls. Under it, on a darker band, the Trophy part: the potions, with
	their price in Trophies.

	  ShopPanel.render(screen) / open(onClosed?) / isOpen()
	  ShopPanel.on(action, callback)   "buy"(key) a Game Pass or trail,
	                                   "egg"(index) a paid egg's odds,
	                                   "potion"(kind)
	  ShopPanel.press(action, ...)     (tests) runs a press
	  ShopPanel.texts() -> { [string]: string }   (tests) what is drawn

	Looks in Theme.shop, texts in Labels.shop.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Labels = require(ReplicatedStorage.Shared.content.Labels)
local ShopView = require(script.Parent.Parent.state.ShopView)
local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)
local PanelHost = require(script.Parent.PanelHost)

local LOOK = Theme.shop
local INK = Theme.colors.ink

local ShopPanel = {}

local listeners: { [string]: { (...any) -> () } } = {}
local window: Frame? = nil
local robux: ScrollingFrame? = nil
local band: Frame? = nil

type CardParts = { card: Frame, button: TextButton, caption: TextLabel, name: TextLabel }
type PotionParts = { button: TextButton, caption: TextLabel, name: TextLabel, text: TextLabel }

local cardParts: { [string]: CardParts } = {}
local cardOrder: { string } = {}
local potionParts: { [string]: PotionParts } = {}
local potionOrder: { string } = {}

local function emit(action: string, ...: any)
	for _, callback in listeners[action] or {} do
		callback(...)
	end
end

function ShopPanel.on(action: string, callback: (...any) -> ())
	listeners[action] = listeners[action] or {}
	table.insert(listeners[action], callback)
end

function ShopPanel.press(action: string, ...: any)
	emit(action, ...)
end

local function label(name: string, value: string, size: number, color: Color3, order: number, parent: Instance, bold: boolean?): TextLabel
	local text = Widgets.text({ name = name, text = value, size = size, color = color, bold = bold })
	text.LayoutOrder = order
	text.Parent = parent
	return text
end

-- The round icon on top of a card: a Game Pass's emoji, a trail's colours
-- or a paid egg's.
local function icon(entry: ShopView.Card): Frame
	local size = LOOK.iconSize
	local circle = Instance.new("Frame")
	circle.Name = "Icon"
	circle.Size = UDim2.fromOffset(size, size)
	Widgets.border(circle, 4)
	if entry.kind == "trail" then
		Widgets.corner(circle, UDim.new(0, 14))
		circle.Size = UDim2.fromOffset(size + 30, size)
		circle.BackgroundColor3 = Theme.colors.white
		local colors = (Theme.trails.colors :: any)[entry.trail or ""] or Theme.trails.fallback
		local gradient = Instance.new("UIGradient")
		gradient.Color = ColorSequence.new(colors[1], colors[2])
		gradient.Rotation = 45
		gradient.Parent = circle
		return circle
	end
	Widgets.corner(circle, UDim.new(0.5, 0))
	local emoji: string
	if entry.kind == "egg" then
		circle.BackgroundColor3 = Theme.pets.eggHeaders[entry.index or 1] or Theme.colors.gold
		emoji = LOOK.eggIcon
	else
		circle.BackgroundColor3 = (LOOK.iconColors :: { [string]: Color3 })[entry.key] or Theme.colors.gold
		emoji = (LOOK.icons :: { [string]: string })[entry.key] or "?"
	end
	local glyph = Widgets.text({ name = "Glyph", text = emoji, size = math.floor(size * 0.5) })
	glyph.AnchorPoint = Vector2.new(0.5, 0.5)
	glyph.Position = UDim2.fromScale(0.5, 0.5)
	glyph.Parent = circle
	return circle
end

local function buildCard(entry: ShopView.Card, order: number, parent: Instance): CardParts
	local card = Instance.new("Frame")
	card.Name = `{entry.kind}_{entry.key}`
	card.LayoutOrder = order
	card.BackgroundColor3 = Theme.colors.white
	Widgets.corner(card, UDim.new(0, 18))
	Widgets.border(card, 4)
	Widgets.padding(card, 8, 8, 8, 8)
	local layout = Widgets.list(card, Enum.FillDirection.Vertical, 4)
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	local mark = icon(entry)
	mark.LayoutOrder = 1
	mark.Parent = card
	local name = label("Name", entry.name, 15, INK, 2, card)
	local text = label("Text", entry.text, 11, Theme.colors.muted, 3, card, true)
	text.AutomaticSize = Enum.AutomaticSize.Y
	text.Size = UDim2.fromOffset(LOOK.cardSize.X - 20, 0)
	text.TextWrapped = true
	local button, _, caption = Widgets.button({
		name = "Buy",
		size = Vector2.new(120, 34),
		color = LOOK.buy,
		text = entry.price,
		textSize = 14,
		radius = 12,
		border = 4,
	})
	button.LayoutOrder = 4
	local kind, key, index = entry.kind, entry.key, entry.index
	button.Activated:Connect(function()
		if kind == "egg" then
			emit("egg", index)
		else
			emit("buy", key)
		end
	end)
	button.Parent = card
	card.Parent = parent
	return { card = card, button = button, caption = caption, name = name }
end

local function buildPotion(entry: ShopView.PotionCard, order: number, parent: Instance, width: number): PotionParts
	local card = Instance.new("Frame")
	card.Name = entry.kind
	card.LayoutOrder = order
	card.Size = UDim2.fromOffset(width, LOOK.trophyHeight)
	card.BackgroundColor3 = LOOK.trophyCard
	Widgets.corner(card, UDim.new(0, 18))
	Widgets.border(card, 4)
	Widgets.padding(card, 12, 12)
	local layout = Widgets.list(card, Enum.FillDirection.Horizontal, 12)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	local circle = Instance.new("Frame")
	circle.Name = "Icon"
	circle.LayoutOrder = 1
	circle.Size = UDim2.fromOffset(LOOK.iconSize, LOOK.iconSize)
	circle.BackgroundColor3 = (Theme.potions.colors :: { [string]: Color3 })[entry.kind] or Theme.colors.gold
	Widgets.corner(circle, UDim.new(0.5, 0))
	Widgets.border(circle, 4)
	local glyph = Widgets.text({ name = "Glyph", text = (Theme.potions.icons :: { [string]: string })[entry.kind] or "?", size = 26 })
	glyph.AnchorPoint = Vector2.new(0.5, 0.5)
	glyph.Position = UDim2.fromScale(0.5, 0.5)
	glyph.Parent = circle
	circle.Parent = card
	local texts = Widgets.group("Texts")
	texts.LayoutOrder = 2
	local textsLayout = Widgets.list(texts, Enum.FillDirection.Vertical, 4)
	textsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	local fill = Instance.new("UIFlexItem")
	fill.FlexMode = Enum.UIFlexMode.Fill
	fill.Parent = texts
	local name = label("Name", entry.name, 15, INK, 1, texts)
	local text = label("Text", entry.text, 11, Theme.colors.muted, 2, texts, true)
	texts.Parent = card
	local button, _, caption = Widgets.button({
		name = "Buy",
		size = Vector2.new(96, 34),
		color = LOOK.trophyBuy,
		text = entry.price,
		textSize = 14,
		radius = 12,
		border = 4,
	})
	button.LayoutOrder = 3
	local kind = entry.kind
	button.Activated:Connect(function()
		emit("potion", kind)
	end)
	button.Parent = card
	card.Parent = parent
	return { button = button, caption = caption, name = name, text = text }
end

function ShopPanel.render(screen: ShopView.Screen)
	local list, trophies = robux, band
	if not list or not trophies then
		return
	end
	-- The cards are made once (what is sold only changes between updates
	-- of the game), but a paid egg may be hidden or shown.
	local shown: { [string]: boolean } = {}
	for order, entry in screen.cards do
		local id = `{entry.kind}_{entry.key}`
		shown[id] = true
		local parts = cardParts[id]
		if parts == nil then
			parts = buildCard(entry, order, list)
			cardParts[id] = parts
			table.insert(cardOrder, id)
		end
		parts.card.Visible = true
		parts.card.BackgroundTransparency = if entry.owned then LOOK.ownedTransparency else 0
		parts.button.BackgroundColor3 = if entry.owned then LOOK.owned else LOOK.buy
		parts.button.Active = not entry.owned
		parts.caption.Text = if entry.owned then Labels.store.owned else entry.price
	end
	for id, parts in cardParts do
		if not shown[id] then
			parts.card.Visible = false
		end
	end
	local count = math.max(1, #screen.potions)
	local width = math.floor((LOOK.width - 56 - 28 - (count - 1) * LOOK.cardGap) / count)
	for order, entry in screen.potions do
		local parts = potionParts[entry.kind]
		if parts == nil then
			parts = buildPotion(entry, order, trophies, width)
			potionParts[entry.kind] = parts
			table.insert(potionOrder, entry.kind)
		end
		parts.caption.Text = entry.price
		parts.text.Text = entry.text
		parts.button.BackgroundColor3 = if entry.affordable then LOOK.trophyBuy else LOOK.trophyBuyOff
	end
end

local function build(): Frame
	local panel, body, close = Widgets.panel({ name = "ShopPanel", title = Labels.shop.title, color = LOOK.header, width = LOOK.width })
	close.Activated:Connect(function()
		PanelHost.close()
	end)
	local inner = LOOK.width - 56

	local list = Instance.new("ScrollingFrame")
	list.Name = "Robux"
	list.LayoutOrder = 1
	list.Size = UDim2.fromOffset(inner, LOOK.robuxHeight)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.ScrollBarThickness = 8
	list.ScrollBarImageColor3 = INK
	Widgets.padding(list, 0, 0, 4, 4)
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(LOOK.cardSize.X, LOOK.cardSize.Y)
	grid.CellPadding = UDim2.fromOffset(LOOK.cardGap, LOOK.cardGap)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	grid.Parent = list
	list.Parent = body

	local trophies = Instance.new("Frame")
	trophies.Name = "Trophies"
	trophies.LayoutOrder = 2
	trophies.Size = UDim2.fromOffset(inner, LOOK.trophyHeight + 28)
	trophies.BackgroundColor3 = LOOK.trophyBand
	Widgets.corner(trophies, UDim.new(0, 20))
	Widgets.padding(trophies, 14, 14, 14, 14)
	local layout = Widgets.list(trophies, Enum.FillDirection.Horizontal, LOOK.cardGap)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	trophies.Parent = body

	table.clear(cardParts)
	table.clear(cardOrder)
	table.clear(potionParts)
	table.clear(potionOrder)
	robux, band = list, trophies
	panel.Visible = false
	return panel
end

function ShopPanel.open(onClosed: (() -> ())?)
	if window then
		PanelHost.open(window, onClosed)
	end
end

function ShopPanel.isOpen(): boolean
	return window ~= nil and PanelHost.isOpen(window :: Frame)
end

-- What is drawn, for tests: each card "Name=price" (or OWNED), in order.
function ShopPanel.texts(): { [string]: string }
	local cards = {}
	for _, id in cardOrder do
		local parts = cardParts[id]
		if parts.card.Visible then
			table.insert(cards, `{parts.name.Text}={parts.caption.Text}`)
		end
	end
	local potions = {}
	for _, kind in potionOrder do
		local parts = potionParts[kind]
		table.insert(potions, `{parts.name.Text}={parts.caption.Text}`)
	end
	return { cards = table.concat(cards, ","), potions = table.concat(potions, ",") }
end

function ShopPanel.build(): Frame
	window = build()
	return window :: Frame
end

function ShopPanel.init()
	ShopPanel.build()
end

return ShopPanel

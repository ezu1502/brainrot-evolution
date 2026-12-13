--!strict
--[[
	The TITLES panel (canvas board 22). It only draws a TitlesView screen and
	reports presses; the feature (client/features/Titling) asks the server.

	Top: the title equipped (shown over the head) with its Power, the chance
	of each rarity, the Title Luck; ROLL with its price, Auto Roll ON/OFF and
	the collection count. Below, two tabs (decided 2026-12-12): MY TITLES
	(the ones owned, the strongest first; a press equips one, or unequips the
	one equipped) and CATALOG (every title, those not had yet as "???").

	  TitlesPanel.render(screen) / open() / isOpen()
	  TitlesPanel.setAutoRoll(on)
	  TitlesPanel.showRoll(name, rarity, isNew)   the last roll, next to the tabs
	  TitlesPanel.on(action, callback)   "roll"(), "autoRoll"(),
	                                     "equip"(id), "unequip"()
	  TitlesPanel.press(action, ...)     (tests) runs a press
	  TitlesPanel.showTab(tab)           "mine" or "catalog"
	  TitlesPanel.texts() -> { [string]: string }   (tests) what is drawn

	Looks in Theme.titles and Theme.rarities, texts in Labels.titles.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NumberFormat = require(ReplicatedStorage.Shared.core.NumberFormat)
local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local TitlesView = require(script.Parent.Parent.state.TitlesView)
local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)
local PanelHost = require(script.Parent.PanelHost)

local LOOK = Theme.titles
local TEXT = Labels.titles
local INK = Theme.colors.ink

local TitlesPanel = {}

local listeners: { [string]: { (...any) -> () } } = {}
local window: Frame? = nil
local parts: any = {}
local tab = "mine"
local lastScreen: TitlesView.Screen? = nil

local function emit(action: string, ...: any)
	for _, callback in listeners[action] or {} do
		callback(...)
	end
end

function TitlesPanel.on(action: string, callback: (...any) -> ())
	listeners[action] = listeners[action] or {}
	table.insert(listeners[action], callback)
end

function TitlesPanel.press(action: string, ...: any)
	emit(action, ...)
end

local function multiplierText(value: number): string
	return "x" .. NumberFormat.short(BigNum.fromNumber(value))
end

local function chanceText(chance: number): string
	if chance >= 10 then
		return string.format("%d%%", math.floor(chance + 0.5))
	elseif chance >= 1 then
		return (string.format("%.1f", chance):gsub("%.0$", "")) .. "%"
	end
	return (string.format("%.2f", chance):gsub("0+$", "")) .. "%"
end

local function rarityColor(rarity: string): Color3
	return (Theme.rarities :: any)[rarity] or INK
end

local function rarityName(rarity: string): string
	return string.upper((Labels.rarities :: any)[rarity] or rarity)
end

local function label(name: string, value: string, size: number, color: Color3, order: number, parent: Instance, bold: boolean?): TextLabel
	local text = Widgets.text({ name = name, text = value, size = size, color = color, bold = bold })
	text.LayoutOrder = order
	text.Parent = parent
	return text
end

local function chip(rarity: string, text: string, order: number, parent: Instance)
	local box = Instance.new("Frame")
	box.Name = rarity
	box.LayoutOrder = order
	box.BackgroundColor3 = rarityColor(rarity)
	box.AutomaticSize = Enum.AutomaticSize.X
	box.Size = UDim2.fromOffset(0, 20)
	Widgets.corner(box, UDim.new(0, 8))
	Widgets.border(box, 2)
	Widgets.padding(box, 7, 7)
	Widgets.list(box, Enum.FillDirection.Horizontal, 0)
	Widgets.text({ name = "Text", text = text, size = 11 }).Parent = box
	box.Parent = parent
end

-- Tiles ----------------------------------------------------------------------------

local function tile(entry: TitlesView.Tile, order: number): TextButton
	local made = Instance.new("TextButton")
	made.Name = entry.id
	made.Text = ""
	made.AutoButtonColor = false
	made.LayoutOrder = order
	made.BackgroundColor3 = if entry.owned then Theme.colors.white else LOOK.locked
	Widgets.corner(made, UDim.new(0, 12))
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness = if entry.equipped then 5 else 4
	stroke.Color = if entry.equipped then LOOK.equipped elseif entry.owned then rarityColor(entry.rarity) else LOOK.lockedBorder
	stroke.Parent = made
	Widgets.padding(made, 10, 8, 4, 4)
	local layout = Widgets.list(made, Enum.FillDirection.Vertical, 2)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Left

	local name = label("Name", entry.name or TEXT.hidden, 15, if entry.owned then rarityColor(entry.rarity) else Theme.colors.muted, 1, made)
	local details = { if entry.equipped then TEXT.equipped else rarityName(entry.rarity), multiplierText(entry.multiplier) }
	if tab == "catalog" and entry.chance then
		table.insert(details, chanceText(entry.chance))
	end
	local detail = label("Details", table.concat(details, "  "), 11, Theme.colors.muted, 2, made, true)
	-- Fixed widths, so long names end in "..." instead of growing the tile.
	for _, text in { name, detail } do
		text.AutomaticSize = Enum.AutomaticSize.None
		text.Size = UDim2.new(1, 0, 0, text.TextSize + 4)
		text.TextXAlignment = Enum.TextXAlignment.Left
		text.TextTruncate = Enum.TextTruncate.AtEnd
	end

	made.Activated:Connect(function()
		if entry.equipped then
			emit("unequip")
		elseif entry.owned then
			emit("equip", entry.id)
		end
	end)
	return made
end

local function paintGrid()
	local screen = lastScreen
	local grid = parts.grid
	if not screen or not grid then
		return
	end
	for _, child in grid:GetChildren() do
		if child:IsA("GuiButton") then
			child:Destroy()
		end
	end
	local list = if tab == "catalog" then screen.catalog else screen.mine
	for order, entry in list do
		tile(entry, order).Parent = grid
	end
	parts.empty.Visible = #list == 0
	parts.mineTab.BackgroundColor3 = if tab == "mine" then LOOK.tabOn else LOOK.tabOff
	parts.catalogTab.BackgroundColor3 = if tab == "catalog" then LOOK.tabOn else LOOK.tabOff
end

function TitlesPanel.render(screen: TitlesView.Screen)
	lastScreen = screen
	if not parts.grid then
		return
	end
	local equipped = screen.equipped
	if equipped then
		parts.equippedName.Text = `{equipped.name}  {string.format(TEXT.power, NumberFormat.short(BigNum.fromNumber(equipped.multiplier)))}`
		parts.equippedName.TextColor3 = rarityColor(equipped.rarity)
	else
		parts.equippedName.Text = TEXT.none
		parts.equippedName.TextColor3 = Theme.colors.muted
	end
	local chips = parts.chips
	for _, child in chips:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for order, entry in screen.chips do
		chip(entry.rarity, `{(Labels.rarities :: any)[entry.rarity] or entry.rarity} {chanceText(entry.chance)}`, order, chips)
	end
	parts.luck.Text = string.format(TEXT.luck, NumberFormat.short(BigNum.fromNumber(screen.luck)))
	parts.price.Text = `🏆 {NumberFormat.short(screen.price)}`
	parts.roll.BackgroundColor3 = if screen.canRoll then LOOK.roll else LOOK.rollOff
	parts.collection.Text = string.format(TEXT.collection, screen.owned, screen.total)
	paintGrid()
end

function TitlesPanel.showTab(which: string)
	tab = if which == "catalog" then "catalog" else "mine"
	paintGrid()
end

function TitlesPanel.setAutoRoll(on: boolean)
	if parts.autoChip then
		parts.autoChip.Text = if on then TEXT.on else TEXT.off
		parts.autoChip.TextColor3 = if on then Theme.colors.green else Theme.colors.white
	end
end

function TitlesPanel.showRoll(name: string, rarity: string, isNew: boolean)
	local last = parts.last
	if not last then
		return
	end
	last.Text = string.format(if isNew then TEXT.rolledNew else TEXT.rolledOld, name)
	last.TextColor3 = if isNew then rarityColor(rarity) else Theme.colors.muted
end

-- Building ------------------------------------------------------------------------

local function build(): Frame
	local panel, body, close = Widgets.panel({ name = "TitlesPanel", title = TEXT.title, color = LOOK.header, width = LOOK.width })
	close.Activated:Connect(function()
		PanelHost.close()
	end)
	local inner = LOOK.width - 56

	-- Top: what is equipped and the chances | ROLL, Auto Roll, collection.
	local top = Instance.new("Frame")
	top.Name = "Top"
	top.LayoutOrder = 1
	top.BackgroundTransparency = 1
	top.Size = UDim2.fromOffset(inner, 0)
	top.AutomaticSize = Enum.AutomaticSize.Y
	local topLayout = Widgets.list(top, Enum.FillDirection.Horizontal, 18)
	topLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	topLayout.VerticalAlignment = Enum.VerticalAlignment.Top

	local info = Instance.new("Frame")
	info.Name = "Info"
	info.LayoutOrder = 1
	info.BackgroundTransparency = 1
	info.Size = UDim2.fromOffset(inner - 240, 0)
	info.AutomaticSize = Enum.AutomaticSize.Y
	local infoLayout = Widgets.list(info, Enum.FillDirection.Vertical, 6)
	infoLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	label("Hint", TEXT.equippedHint, 13, Theme.colors.muted, 1, info, true)
	local equippedName = Widgets.text({ name = "Equipped", text = TEXT.none, size = 28, stroke = Theme.stroke.small })
	equippedName.LayoutOrder = 2
	equippedName.Parent = info
	local chips = Instance.new("Frame")
	chips.Name = "Chips"
	chips.LayoutOrder = 3
	chips.BackgroundTransparency = 1
	chips.Size = UDim2.fromOffset(inner - 240, 22)
	local chipsLayout = Widgets.list(chips, Enum.FillDirection.Horizontal, 6)
	chipsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	chips.Parent = info
	local luck = label("Luck", "", 12, Theme.colors.muted, 4, info, true)
	info.Parent = top

	local side = Instance.new("Frame")
	side.Name = "Side"
	side.LayoutOrder = 2
	side.BackgroundTransparency = 1
	side.Size = UDim2.fromOffset(222, 0)
	side.AutomaticSize = Enum.AutomaticSize.Y
	Widgets.list(side, Enum.FillDirection.Vertical, 8)
	local roll, price, rollCaption = Widgets.button({
		name = "Roll",
		size = Vector2.new(210, 56),
		color = LOOK.roll,
		text = TEXT.roll,
		textSize = 24,
		radius = 18,
		border = 5,
		chip = { text = "", color = Theme.colors.paleGold },
	})
	rollCaption.TextXAlignment = Enum.TextXAlignment.Center
	roll.LayoutOrder = 1
	roll.Activated:Connect(function()
		emit("roll")
	end)
	roll.Parent = side
	local auto, autoChip = Widgets.button({
		name = "AutoRoll",
		size = Vector2.new(210, 44),
		color = LOOK.autoRoll,
		text = TEXT.autoRoll,
		textSize = 16,
		radius = 14,
		border = 4,
		chip = { text = TEXT.off, color = Theme.colors.white, width = 52 },
	})
	auto.LayoutOrder = 2
	auto.Activated:Connect(function()
		emit("autoRoll")
	end)
	auto.Parent = side
	local collection = label("Collection", "", 14, INK, 3, side)
	side.Parent = top
	top.Parent = body

	-- Tabs and the last roll.
	local tabs = Instance.new("Frame")
	tabs.Name = "Tabs"
	tabs.LayoutOrder = 2
	tabs.BackgroundTransparency = 1
	tabs.Size = UDim2.fromOffset(inner, 40)
	local tabsLayout = Widgets.list(tabs, Enum.FillDirection.Horizontal, 10)
	tabsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	local function tabButton(name: string, text: string, order: number, which: string): TextButton
		local made = Widgets.button({
			name = name,
			size = Vector2.new(160, 40),
			color = LOOK.tabOff,
			text = text,
			textSize = 15,
			radius = 12,
			border = 4,
		})
		made.LayoutOrder = order
		made.Activated:Connect(function()
			TitlesPanel.showTab(which)
		end)
		made.Parent = tabs
		return made
	end
	local mineTab = tabButton("MineTab", TEXT.mine, 1, "mine")
	local catalogTab = tabButton("CatalogTab", TEXT.catalog, 2, "catalog")
	local last = label("LastRoll", "", 16, Theme.colors.muted, 3, tabs)
	local fill = Instance.new("UIFlexItem")
	fill.FlexMode = Enum.UIFlexMode.Fill
	fill.Parent = last
	last.TextXAlignment = Enum.TextXAlignment.Right
	tabs.Parent = body

	-- The tiles.
	local grid = Instance.new("ScrollingFrame")
	grid.Name = "Grid"
	grid.LayoutOrder = 3
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.Size = UDim2.fromOffset(inner, LOOK.gridHeight)
	grid.CanvasSize = UDim2.new()
	grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	grid.ScrollBarThickness = 6
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.new(1 / LOOK.columns, -12, 0, LOOK.tileHeight)
	layout.CellPadding = UDim2.fromOffset(10, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid
	Widgets.padding(grid, 6, 10, 6, 6)
	local empty = label("Empty", TEXT.empty, 15, Theme.colors.muted, 0, grid, true)
	empty.Visible = false
	grid.Parent = body

	parts = {
		grid = grid,
		empty = empty,
		equippedName = equippedName,
		chips = chips,
		luck = luck,
		price = price,
		roll = roll,
		autoChip = autoChip,
		collection = collection,
		mineTab = mineTab,
		catalogTab = catalogTab,
		last = last,
	}
	panel.Visible = false
	return panel
end

function TitlesPanel.open()
	if window then
		PanelHost.open(window)
	end
end

function TitlesPanel.isOpen(): boolean
	return window ~= nil and PanelHost.isOpen(window :: Frame)
end

-- What is drawn, for tests.
function TitlesPanel.texts(): { [string]: string }
	local names = {}
	if parts.grid then
		local tiles: { GuiButton } = {}
		for _, child in parts.grid:GetChildren() do
			if child:IsA("GuiButton") then
				table.insert(tiles, child)
			end
		end
		table.sort(tiles, function(a: GuiButton, b: GuiButton): boolean
			return a.LayoutOrder < b.LayoutOrder
		end)
		for _, made in tiles do
			local name = made:FindFirstChild("Name")
			table.insert(names, if name and name:IsA("TextLabel") then name.Text else "")
		end
	end
	return {
		equipped = if parts.equippedName then parts.equippedName.Text else "",
		price = if parts.price then parts.price.Text else "",
		collection = if parts.collection then parts.collection.Text else "",
		auto = if parts.autoChip then parts.autoChip.Text else "",
		last = if parts.last then parts.last.Text else "",
		chips = tostring(if parts.chips then #parts.chips:GetChildren() - 1 else 0), -- minus the layout
		tiles = table.concat(names, ","),
		tab = tab,
	}
end

function TitlesPanel.build(): Frame
	tab = "mine"
	window = build()
	return window :: Frame
end

function TitlesPanel.init()
	TitlesPanel.build()
end

return TitlesPanel

--!strict
--[[
	The TELEPORT panel (canvas board 16; a first version, to be polished):
	a tab per world, and under it a grid with the world's destinations. A
	Stage tile shows its number, the recommended Power and what its Return
	Pad pays; boss Stages carry a BOSS mark. Tiles not open to the player
	are grey with a lock; a line under the grid explains the rule. The grid
	scrolls, so more Stages (or other kinds of places later) fit.

	  TeleportPanel.setCatalog(catalog)    what the server says exists
	  TeleportPanel.render(highestStageCleared, trophyBonus?)
	      trophyBonus: the Trophy Bonus Upgrade (tiles show rewards x it)
	  TeleportPanel.open() / close() / isOpen()
	  TeleportPanel.onChoose(callback(id)) an open tile was picked
	  TeleportPanel.build() -> Frame       (exposed for tests)

	A tile is made per destination kind (TILES below): a new kind of place is
	one more function there. Looks in Theme.teleport, texts in Labels.teleport.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NumberFormat = require(ReplicatedStorage.Shared.core.NumberFormat)
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Destinations = require(ReplicatedStorage.Shared.rules.Destinations)
local Stages = require(ReplicatedStorage.Shared.rules.Stages)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)
local PanelHost = require(script.Parent.PanelHost)

export type Entry = { id: string, kind: string, index: number }
export type Catalog = { worlds: { { id: string, destinations: { Entry } } } }

type Tile = { entry: Entry, world: string, button: TextButton, lock: TextLabel }

local LOOK = Theme.teleport
local TEXT = Labels.teleport

local TeleportPanel = {}

local window: Frame? = nil
local tabsRow: Frame? = nil
local grid: ScrollingFrame? = nil
local ruleLabel: TextLabel? = nil
local catalog: Catalog = { worlds = {} }
local selectedWorld: string? = nil
local skipParts: { button: TextButton, caption: TextLabel, chip: TextLabel }? = nil
local skipListeners: { () -> () } = {}
local tiles: { Tile } = {}
local highest = 0
local bonusNow = 1
local listeners: { (id: string) -> () } = {}

local function text(name: string, value: string, size: number, color: Color3, order: number, parent: Instance): TextLabel
	local label = Widgets.text({ name = name, text = value, size = size, color = color })
	label.LayoutOrder = order
	label.Parent = parent
	return label
end

-- One function per destination kind: fills a tile's face.
local TILES: { [string]: (button: TextButton, entry: Entry) -> () } = {
	stage = function(button: TextButton, entry: Entry)
		local stages = Stages.default
		text("Caption", TEXT.stageCaption, 12, Theme.colors.ink, 1, button)
		text("Number", tostring(entry.index), 30, Theme.colors.ink, 2, button)
		text("Power", string.format(TEXT.power, NumberFormat.short(stages.recommendedPower(entry.index))), 12, Theme.colors.muted, 3, button)
		text("Trophies", string.format(TEXT.trophies, NumberFormat.short(Stats.withTrophyBonus(stages.rewardOf(entry.index, 1), bonusNow))), 12, LOOK.trophyText, 4, button)
		if stages.bossOf(entry.index) then
			local badge = Widgets.text({ name = "Boss", text = TEXT.boss, size = 11 })
			badge.BackgroundColor3 = LOOK.bossBadge
			badge.BackgroundTransparency = 0
			badge.Position = UDim2.fromOffset(-6, -10)
			badge.ZIndex = 3
			Widgets.corner(badge, UDim.new(0, 9))
			Widgets.border(badge, 3)
			Widgets.padding(badge, 6, 6, 1, 1)
			badge.Parent = button
		end
	end,
}

local function choose(tile: Tile)
	local destination = Destinations.parse(tile.entry.id)
	if destination == nil or not Destinations.isOpen(destination, highest) then
		return
	end
	for _, listener in listeners do
		listener(tile.entry.id)
	end
end

local function paint()
	for _, tile in tiles do
		local destination = Destinations.parse(tile.entry.id)
		local open = destination ~= nil and Destinations.isOpen(destination, highest)
		tile.button.Visible = tile.world == selectedWorld
		tile.button.BackgroundColor3 = if open then LOOK.tileOpen else LOOK.tileLocked
		tile.lock.Visible = not open
	end
	local rule = ruleLabel
	if rule then
		rule.Text = if highest >= 2 then string.format(TEXT.rule, highest) else TEXT.ruleNone
	end
end

local function rebuild()
	local row, area = tabsRow, grid
	if not row or not area then
		return
	end
	for _, child in row:GetChildren() do
		if child:IsA("GuiButton") then
			child:Destroy()
		end
	end
	for _, tile in tiles do
		tile.button:Destroy()
	end
	table.clear(tiles)
	if selectedWorld == nil and catalog.worlds[1] then
		selectedWorld = catalog.worlds[1].id
	end
	for order, world in catalog.worlds do
		local selected = world.id == selectedWorld
		local tab = Widgets.button({
			name = world.id,
			size = Vector2.new(150, 40),
			color = if selected then Theme.colors.tomato else LOOK.tabIdle,
			text = (TEXT.worlds :: { [string]: string })[world.id] or world.id,
			textSize = 16,
			radius = 20,
			border = 4,
		})
		tab.LayoutOrder = order
		tab.Activated:Connect(function()
			selectedWorld = world.id
			rebuild()
		end)
		tab.Parent = row
		for index, entry in world.destinations do
			local build = TILES[entry.kind]
			if not build then
				continue
			end
			local button = Instance.new("TextButton")
			button.Name = entry.id
			button.Text = ""
			button.AutoButtonColor = false
			button.LayoutOrder = index
			Widgets.corner(button, UDim.new(0, 16))
			Widgets.border(button, 5)
			Widgets.shade(button, 7 / LOOK.tileSize.Y)
			Widgets.list(button, Enum.FillDirection.Vertical, 1)
			build(button, entry)
			local lock = Widgets.text({ name = "Lock", text = TEXT.locked, size = 14 })
			lock.AnchorPoint = Vector2.new(1, 0)
			lock.Position = UDim2.new(1, -6, 0, 6)
			lock.ZIndex = 3
			lock.Parent = button
			Widgets.pressable(button)
			button.Parent = area
			local tile: Tile = { entry = entry, world = world.id, button = button, lock = lock }
			button.Activated:Connect(function()
				choose(tile)
			end)
			table.insert(tiles, tile)
		end
	end
	-- Worlds still to come: grey tabs that do nothing (Labels.teleport.soon).
	for order, text in TEXT.soon do
		local soon, _, caption = Widgets.button({
			name = `Soon{order}`,
			size = Vector2.new(LOOK.soonWidth, 40),
			color = LOOK.tabSoon,
			text = text,
			textSize = 14,
			radius = 20,
			border = 4,
		})
		soon.LayoutOrder = #catalog.worlds + order
		soon.AutoButtonColor = false
		caption.TextColor3 = Theme.colors.disabledText
		soon.Parent = row
	end
	paint()
end

-- The Skip Stage button: its text and chip, or nil to hide it.
function TeleportPanel.setSkip(text: string?, chip: string?)
	local parts = skipParts
	if not parts then
		return
	end
	parts.button.Visible = text ~= nil
	parts.caption.Text = text or ""
	parts.chip.Text = chip or ""
end

function TeleportPanel.onSkip(callback: () -> ())
	table.insert(skipListeners, callback)
end

function TeleportPanel.skipText(): string?
	local parts = skipParts
	return if parts and parts.button.Visible then `{parts.caption.Text} {parts.chip.Text}` else nil
end

-- The texts of the world tabs, in order (tests).
function TeleportPanel.tabs(): { string }
	local list = {}
	local row = tabsRow
	if row then
		local buttons: { GuiButton } = {}
		for _, child in row:GetChildren() do
			if child:IsA("GuiButton") then
				table.insert(buttons, child)
			end
		end
		table.sort(buttons, function(a: GuiButton, b: GuiButton): boolean
			return a.LayoutOrder < b.LayoutOrder
		end)
		for _, button in buttons do
			local text = button:FindFirstChild("Text")
			table.insert(list, if text and text:IsA("TextLabel") then text.Text else "")
		end
	end
	return list
end

function TeleportPanel.build(): Frame
	table.clear(tiles)
	local panel, body, close = Widgets.panel({
		name = "TeleportPanel",
		title = TEXT.title,
		color = Theme.colors.tomato,
		width = LOOK.width,
	})
	close.Activated:Connect(function()
		PanelHost.close()
	end)
	local inner = LOOK.width - 56

	local row = Instance.new("Frame")
	row.Name = "Worlds"
	row.LayoutOrder = 1
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromOffset(inner, 40)
	local rowList = Widgets.list(row, Enum.FillDirection.Horizontal, 10)
	rowList.HorizontalAlignment = Enum.HorizontalAlignment.Left
	row.Parent = body

	local area = Instance.new("ScrollingFrame")
	area.Name = "Destinations"
	area.LayoutOrder = 2
	area.BackgroundTransparency = 1
	area.BorderSizePixel = 0
	area.Size = UDim2.fromOffset(inner + 8, LOOK.gridHeight)
	area.CanvasSize = UDim2.new()
	area.AutomaticCanvasSize = Enum.AutomaticSize.Y
	area.ScrollBarThickness = 6
	area.ScrollingDirection = Enum.ScrollingDirection.Y
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(LOOK.tileSize.X, LOOK.tileSize.Y)
	layout.CellPadding = UDim2.fromOffset(LOOK.gap, LOOK.gap)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = area
	-- Room for the outlines and the BOSS marks at the edges.
	Widgets.padding(area, 8, 8, 12, 8)
	area.Parent = body

	local rule = Widgets.text({ name = "RuleText", text = "", size = 15, color = Theme.colors.muted, bold = true })
	rule.LayoutOrder = 3
	rule.Parent = body

	-- Skip Stage (Robux, Phase 9): shown when there is a Stage to skip to.
	local skip, skipChip, skipCaption = Widgets.button({
		name = "SkipStage",
		size = Vector2.new(320, 48),
		color = Theme.colors.magenta,
		text = "",
		textSize = 17,
		radius = 14,
		border = 4,
		chip = { text = "", color = Theme.colors.paleGold },
	})
	skip.LayoutOrder = 4
	skip.Visible = false
	skip.Activated:Connect(function()
		for _, listener in skipListeners do
			listener()
		end
	end)
	skip.Parent = body
	skipParts = { button = skip, caption = skipCaption, chip = skipChip :: TextLabel }

	window, tabsRow, grid, ruleLabel = panel, row, area, rule
	panel.Visible = false
	rebuild()
	return panel
end

function TeleportPanel.setCatalog(newCatalog: Catalog)
	catalog = newCatalog
	-- A world that is gone from the catalog is no longer selected.
	local stillThere = false
	for _, world in newCatalog.worlds do
		if world.id == selectedWorld then
			stillThere = true
		end
	end
	if not stillThere then
		selectedWorld = nil
	end
	rebuild()
end

function TeleportPanel.render(highestStageCleared: number, trophyBonus: number?)
	highest = highestStageCleared
	local bonus = trophyBonus or bonusNow
	if bonus ~= bonusNow then
		bonusNow = bonus
		rebuild() -- the tiles' Trophy texts change
		return
	end
	paint()
end

function TeleportPanel.open()
	local panel = window
	if panel then
		PanelHost.open(panel)
	end
end

function TeleportPanel.close()
	local panel = window
	if panel and PanelHost.isOpen(panel) then
		PanelHost.close()
	end
end

function TeleportPanel.isOpen(): boolean
	return window ~= nil and PanelHost.isOpen(window :: Frame)
end

function TeleportPanel.onChoose(callback: (id: string) -> ())
	table.insert(listeners, callback)
end

-- What clicking a tile does (for tests).
function TeleportPanel.pick(id: string)
	for _, tile in tiles do
		if tile.entry.id == id then
			choose(tile)
		end
	end
end

-- The tiles now, for tests: id -> open.
function TeleportPanel.tiles(): { [string]: boolean }
	local result = {}
	for _, tile in tiles do
		result[tile.entry.id] = not tile.lock.Visible
	end
	return result
end

function TeleportPanel.init()
	TeleportPanel.build()
end

return TeleportPanel

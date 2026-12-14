--!strict
--[[
	The HUD shell: one ScreenGui with regions anchored to the screen edges,
	built from HudLayout with Widgets.

	The buttons have NO action yet. A feature connects to its button by id,
	without touching the HUD:
	  Hud.button("rebirth").Activated:Connect(openRebirth)
	  Hud.setText("rebirths", "12")          -- counters, chips, badges
	Other modules put their own pieces in the centre stack, in the order
	HudLayout.center.slots gives: Hud.mount("power", frame), or ask for a
	region of their own: Hud.region(name, anchor, position).

	Smaller screens: every region scales down (never up) towards its own edge,
	margins included, so the regions keep their places.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)
local HudLayout = require(script.Parent.HudLayout)

local Hud = {}

type Region = { frame: Frame, base: UDim2, scale: UIScale }

local regions: { Region } = {}
local buttons: { [string]: GuiButton } = {}
local texts: { [string]: TextLabel } = {}
local center: Frame? = nil
local root: ScreenGui? = nil
local currentScale = 1
-- Buttons shown as locked: their own colour, kept to put back, and the lock.
local locks: { [string]: { color: Color3, badge: TextLabel } } = {}

local function register(id: string, button: GuiButton)
	assert(buttons[id] == nil, `HUD id "{id}" is used twice`)
	buttons[id] = button
end

local function region(gui: ScreenGui, name: string, anchor: Vector2, position: UDim2): Frame
	local frame = Widgets.group(name)
	frame.AnchorPoint = anchor
	frame.Position = position
	local scale = Instance.new("UIScale")
	scale.Scale = currentScale
	scale.Parent = frame
	frame.Position = UDim2.new(position.X.Scale, position.X.Offset * currentScale, position.Y.Scale, position.Y.Offset * currentScale)
	frame.Parent = gui
	table.insert(regions, { frame = frame, base = position, scale = scale })
	return frame
end

local function rescale(s: number)
	currentScale = s
	for _, entry in regions do
		local base = entry.base
		entry.scale.Scale = s
		entry.frame.Position = UDim2.new(base.X.Scale, base.X.Offset * s, base.Y.Scale, base.Y.Offset * s)
	end
end

local function buildCounters(gui: ScreenGui)
	local layout = HudLayout.counters
	local frame = region(gui, "Counters", Vector2.new(0, 0), UDim2.fromOffset(HudLayout.margin, HudLayout.top))
	Widgets.list(frame, Enum.FillDirection.Horizontal, layout.gap)
	for index, item in layout.items do
		local pill, value = Widgets.pill({
			name = item.id,
			icon = item.icon or {},
			color = item.color,
			value = item.value or "",
			caption = item.text,
			captionColor = item.captionColor or Theme.colors.white,
		})
		pill.LayoutOrder = index
		pill.Parent = frame
		texts[item.id] = value
	end
end

local function buildTiles(parent: GuiObject, items: { HudLayout.Item }, size: number)
	for index, item in items do
		local tile = Widgets.tile({ name = item.id, size = size, color = item.color, icon = item.icon or {}, caption = item.text })
		tile.LayoutOrder = index
		if item.badge then
			texts[item.id .. ".badge"] = Widgets.badge(tile, item.badge)
		end
		tile.Parent = parent
		register(item.id, tile)
	end
end

local function buildCorner(gui: ScreenGui)
	local layout = HudLayout.corner
	local frame = region(gui, "Corner", Vector2.new(1, 0), UDim2.new(1, -HudLayout.margin, 0, HudLayout.top))
	Widgets.list(frame, Enum.FillDirection.Horizontal, layout.gap)
	buildTiles(frame, layout.items, layout.tileSize)
end

local function buildMenu(gui: ScreenGui)
	local layout = HudLayout.menu
	local frame = region(gui, "Menu", Vector2.new(0, 0.5), UDim2.new(0, HudLayout.margin, 0.5, 0))
	local rows = math.ceil(#layout.items / layout.columns)
	local width = layout.columns * layout.tileSize + (layout.columns - 1) * layout.gap
	local height = rows * layout.tileSize + (rows - 1) * layout.gap

	-- The grid of menus, and the wide TELEPORT button under it.
	local stack = Widgets.group("Stack")
	Widgets.list(stack, Enum.FillDirection.Vertical, layout.gap)
	stack.Parent = frame

	local grid = Instance.new("Frame")
	grid.Name = "Grid"
	grid.LayoutOrder = 1
	grid.BackgroundTransparency = 1
	grid.Size = UDim2.fromOffset(width, height)
	grid.Parent = stack
	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.fromOffset(layout.tileSize, layout.tileSize)
	gridLayout.CellPadding = UDim2.fromOffset(layout.gap, layout.gap)
	gridLayout.FillDirection = Enum.FillDirection.Horizontal
	gridLayout.FillDirectionMaxCells = layout.columns
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = grid
	buildTiles(grid, layout.items, layout.tileSize)

	local wide = layout.wide
	local wideHeight = wide.height or layout.tileSize
	local teleport = Widgets.button({
		name = wide.id,
		size = Vector2.new(width, wideHeight),
		color = wide.color,
		text = wide.text,
		textSize = 22,
		radius = math.floor(wideHeight / 2),
		border = 5,
		icon = wide.icon,
	})
	teleport.LayoutOrder = 2
	teleport.Parent = stack
	register(wide.id, teleport)

	-- The tab that will fold the menus away.
	local tabSize = layout.collapseTab
	local tab = Instance.new("TextButton")
	tab.Name = "menuToggle"
	tab.AutoButtonColor = false
	tab.AnchorPoint = Vector2.new(0, 0.5)
	tab.Position = UDim2.new(0, width + 8, 0.5, 0)
	tab.Size = UDim2.fromOffset(tabSize.X, tabSize.Y)
	tab.BackgroundColor3 = Theme.colors.ink
	tab.BackgroundTransparency = Theme.panelTransparency
	tab.Font = Theme.font
	tab.Text = "<"
	tab.TextSize = 16
	tab.TextColor3 = Theme.colors.white
	Widgets.corner(tab, UDim.new(0, 12))
	Widgets.pressable(tab)
	tab.Parent = frame
	register("menuToggle", tab)
end

local function buildCenter(gui: ScreenGui)
	local layout = HudLayout.center
	local frame = region(gui, "Center", Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -HudLayout.bottom))
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.Size = UDim2.fromOffset(layout.width, 0)
	Widgets.list(frame, Enum.FillDirection.Vertical, layout.gap)
	center = frame

	local multiplier, value = Widgets.chipButton(layout.multiplier.id, Labels.hud.multiplier, layout.multiplier.value)
	Hud.mount("multiplier", multiplier)
	register(layout.multiplier.id, multiplier)
	texts[layout.multiplier.id] = value

	local purchases = layout.purchases
	local row = Instance.new("Frame")
	row.Name = "Purchases"
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromOffset(layout.width, purchases.height)
	Widgets.list(row, Enum.FillDirection.Horizontal, purchases.gap)
	local count = #purchases.items
	local width = (layout.width - (count - 1) * purchases.gap) / count
	for index, item in purchases.items do
		local button = Widgets.button({
			name = item.id,
			size = Vector2.new(width, purchases.height),
			color = item.color,
			text = item.text,
			textSize = 17,
			radius = 14,
			border = 4,
			icon = item.icon,
		})
		button.LayoutOrder = index
		button.Parent = row
		register(item.id, button)
	end
	Hud.mount("purchases", row)
end

local function buildSide(gui: ScreenGui)
	local layout = HudLayout.side
	local offset = HudLayout.center.width / 2 + layout.offset
	local frame = region(gui, "Side", Vector2.new(0, 1), UDim2.new(0.5, offset, 1, -HudLayout.bottom))
	Widgets.list(frame, Enum.FillDirection.Vertical, layout.gap)
	for index, item in layout.items do
		local button, chip = Widgets.button({
			name = item.id,
			size = Vector2.new(layout.width, layout.height),
			color = item.color,
			text = item.text,
			textSize = 17,
			radius = 14,
			border = 4,
			icon = item.icon,
			chip = item.chip,
		})
		button.LayoutOrder = index
		button.Parent = frame
		register(item.id, button)
		if chip then
			texts[item.id .. ".chip"] = chip
		end
	end
end

-- Builds the whole shell (not yet on screen). Exposed for tests.
function Hud.build(): ScreenGui
	table.clear(regions)
	table.clear(buttons)
	table.clear(texts)
	table.clear(locks)
	currentScale = 1

	local gui = Instance.new("ScreenGui")
	root = gui
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false -- keep clear of Roblox's top bar
	gui.DisplayOrder = 10 -- under the DataGate screen

	buildCounters(gui)
	buildCorner(gui)
	buildMenu(gui)
	buildCenter(gui)
	buildSide(gui)

	Widgets.autoScale(gui, rescale)
	return gui
end

-- A new empty region of the HUD, for a module that owns its own piece (the
-- Stage panel, the strike buttons...). Placed like the shell's regions
-- (offsets in reference pixels) and scaled with them.
function Hud.region(name: string, anchor: Vector2, position: UDim2): Frame
	local gui = root
	assert(gui, "Hud.region before the HUD was built")
	return region(gui, name, anchor, position)
end

-- Puts a piece in the centre stack, at its slot's place.
function Hud.mount(slot: string, object: GuiObject)
	local frame = center
	assert(frame, "Hud.mount before the HUD was built")
	local order = table.find(HudLayout.center.slots, slot)
	assert(order, `unknown HUD slot "{slot}"`)
	object.LayoutOrder = order
	object.Parent = frame
end

function Hud.button(id: string): GuiButton?
	return buttons[id]
end

-- Greys a button out with a lock in its corner (its own badge, if any, is
-- hidden meanwhile), or gives it back its look. Its action is the feature's
-- to refuse: ask Hud.isLocked(id).
function Hud.setLocked(id: string, locked: boolean)
	local button = buttons[id]
	assert(button, `no HUD button "{id}"`)
	local entry = locks[id]
	local ownBadge = texts[id .. ".badge"]
	if locked and not entry then
		local badge = Widgets.badge(button, Labels.journey.locked)
		badge.Name = "Lock"
		locks[id] = { color = button.BackgroundColor3, badge = badge }
		button.BackgroundColor3 = Theme.colors.disabled
		if ownBadge then
			ownBadge.Visible = false
		end
	elseif not locked and entry then
		button.BackgroundColor3 = entry.color
		entry.badge:Destroy()
		locks[id] = nil
		if ownBadge then
			ownBadge.Visible = true
		end
	end
end

-- Shows or hides a button (TELEPORT is hidden on a run).
function Hud.setVisible(id: string, visible: boolean)
	local button = buttons[id]
	assert(button, `no HUD button "{id}"`)
	button.Visible = visible
end

function Hud.isLocked(id: string): boolean
	return locks[id] ~= nil
end

-- A red count on a button (Phase 8: rewards or quests waiting for CLAIM);
-- 0 or nil hides it.
local alerts: { [string]: TextLabel } = {}
function Hud.setAlert(id: string, count: number?)
	local button = buttons[id]
	assert(button, `no HUD button "{id}"`)
	local label = alerts[id]
	if label == nil or label.Parent == nil then
		local made = Widgets.text({ name = "Alert", text = "", size = 14 })
		made.AnchorPoint = Vector2.new(1, 0)
		made.Position = UDim2.new(1, 10, 0, -12)
		made.BackgroundColor3 = Theme.rewards.alert
		made.BackgroundTransparency = 0
		made.ZIndex = 4
		Widgets.corner(made, UDim.new(0.5, 0))
		Widgets.border(made, 3)
		Widgets.padding(made, 7, 7, 3, 3)
		made.Parent = button
		alerts[id] = made
		label = made
	end
	local shown = label :: TextLabel
	shown.Visible = count ~= nil and count > 0
	shown.Text = if count then tostring(count) else ""
end

function Hud.alertOf(id: string): string?
	local label = alerts[id]
	return if label and label.Visible then label.Text else nil
end

function Hud.setText(id: string, text: string)
	local label = texts[id]
	assert(label, `no HUD text "{id}"`)
	label.Text = text
end

-- Every button id, sorted (for tests and tools).
function Hud.ids(): { string }
	local result = {}
	for id in buttons do
		table.insert(result, id)
	end
	table.sort(result)
	return result
end

function Hud.init()
	local gui = Hud.build()
	gui.Parent = (Players.LocalPlayer :: Player):FindFirstChildOfClass("PlayerGui")
end

return Hud

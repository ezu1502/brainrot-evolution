--!strict
--[[
	The PETS panel (canvas board 20) and the PET FUSER panel, in the same
	style. They only draw a PetsView and report presses; the feature
	(client/features/Petting) asks the server.

	  PetsPanel.renderInventory(inventory) / openInventory() / inventoryOpen()
	  PetsPanel.renderFuser(fusions) / openFuser() / closeFuser() / fuserOpen()
	  PetsPanel.on(action, callback)   "equip"(uid), "unequip"(uid),
	                                   "sell"(uid), "equipBest"(), "fuse"(species, tier)
	  PetsPanel.ball(rarity, size) -> Frame   a pet's stand-in (also for the
	                                   egg card and the reveal)
	  PetsPanel.press(action, ...)     (tests) runs a press
	  PetsPanel.texts() -> { [string]: string }   (tests) what is drawn

	Looks in Theme.pets and Theme.rarities, texts in Labels.pets.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NumberFormat = require(ReplicatedStorage.Shared.core.NumberFormat)
local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local PetsView = require(script.Parent.Parent.state.PetsView)
local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)
local PanelHost = require(script.Parent.PanelHost)

local LOOK = Theme.pets
local TEXT = Labels.pets
local INK = Theme.colors.ink

local PetsPanel = {}

local listeners: { [string]: { (...any) -> () } } = {}
local inventoryWindow: Frame? = nil
local fuserWindow: Frame? = nil
local parts: any = {}
local selected: string? = nil
local lastInventory: PetsView.Inventory? = nil

local function emit(action: string, ...: any)
	for _, callback in listeners[action] or {} do
		callback(...)
	end
end

function PetsPanel.on(action: string, callback: (...any) -> ())
	listeners[action] = listeners[action] or {}
	table.insert(listeners[action], callback)
end

function PetsPanel.press(action: string, ...: any)
	emit(action, ...)
end

local function multiplierText(value: number): string
	return "x" .. NumberFormat.short(BigNum.fromNumber(value))
end

function PetsPanel.ball(rarity: string, size: number): Frame
	local ball = Instance.new("Frame")
	ball.Name = "Ball"
	ball.Size = UDim2.fromOffset(size, size)
	ball.BackgroundColor3 = (Theme.rarities :: any)[rarity] or LOOK.hidden
	Widgets.corner(ball, UDim.new(0.5, 0))
	Widgets.border(ball, 3)
	if rarity == "secret" then
		local gradient = Instance.new("UIGradient")
		gradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex("FF3D7F")),
			ColorSequenceKeypoint.new(0.5, Color3.fromHex("3D8BFF")),
			ColorSequenceKeypoint.new(1, Color3.fromHex("FFB400")),
		})
		gradient.Parent = ball
		ball.BackgroundColor3 = Color3.new(1, 1, 1)
	end
	return ball
end

local function label(name: string, value: string, size: number, color: Color3, order: number, parent: Instance, bold: boolean?): TextLabel
	local text = Widgets.text({ name = name, text = value, size = size, color = color, bold = bold })
	text.LayoutOrder = order
	text.Parent = parent
	return text
end

local function button(name: string, text: string, color: Color3, width: number, action: () -> ()): (TextButton, TextLabel)
	local made, _, caption = Widgets.button({
		name = name,
		size = Vector2.new(width, 44),
		color = color,
		text = text,
		textSize = 16,
		radius = 14,
		border = 4,
	})
	made.Activated:Connect(function()
		action()
	end)
	return made, caption
end

-- Inventory ------------------------------------------------------------------

local function paintDetail()
	local inventory = lastInventory
	local detail = parts.detail
	if not inventory or not detail then
		return
	end
	local pet: PetsView.Pet? = nil
	for _, candidate in inventory.pets do
		if candidate.uid == selected then
			pet = candidate
		end
	end
	if pet == nil then
		pet = inventory.pets[1]
		selected = if pet then pet.uid else nil
	end
	detail.Visible = pet ~= nil
	if pet == nil then
		return
	end
	local p = pet :: PetsView.Pet
	if parts.detailBall then
		parts.detailBall:Destroy()
	end
	local ball = PetsPanel.ball(p.rarity, 70)
	ball.LayoutOrder = 1
	ball.Parent = detail
	parts.detailBall = ball
	parts.detailName.Text = p.name
	local tierName = TEXT.tiers[p.tier + 1] or ""
	parts.detailRarity.Text = string.upper((Labels.rarities :: any)[p.rarity] or p.rarity) .. (if tierName ~= "" then " · " .. tierName else "")
	parts.detailRarity.TextColor3 = (Theme.rarities :: any)[p.rarity] or INK
	parts.detailPower.Text = multiplierText(p.multiplier) .. " Power"
	parts.equipCaption.Text = if p.equipped then TEXT.unequip else TEXT.equip
	parts.equipButton.BackgroundColor3 = if p.equipped then LOOK.unequip else LOOK.equip
	parts.sellCaption.Text = `{TEXT.sell} 🏆 {NumberFormat.short(p.sellPrice)}`
end

local function tile(pet: PetsView.Pet, order: number): TextButton
	local made = Instance.new("TextButton")
	made.Name = pet.uid
	made.Text = ""
	made.AutoButtonColor = false
	made.LayoutOrder = order
	made.BackgroundColor3 = Theme.colors.white
	Widgets.corner(made, UDim.new(0, 16))
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness = if pet.uid == selected then 5 else 4
	stroke.Color = if pet.uid == selected then Theme.colors.cyan else ((Theme.rarities :: any)[pet.rarity] or INK)
	stroke.Parent = made
	Widgets.list(made, Enum.FillDirection.Vertical, 3)
	local ball = PetsPanel.ball(pet.rarity, 42)
	ball.LayoutOrder = 1
	ball.Parent = made
	label("Power", multiplierText(pet.multiplier), 13, INK, 2, made)
	local tierName = TEXT.tiers[pet.tier + 1] or ""
	if tierName ~= "" then
		label("Tier", tierName, 10, Theme.colors.paleGold, 3, made).BackgroundTransparency = 1
	end
	if pet.equipped then
		local check = Widgets.text({ name = "Equipped", text = "✓", size = 14 })
		check.AnchorPoint = Vector2.new(1, 0)
		check.Position = UDim2.new(1, -4, 0, 2)
		check.TextColor3 = Theme.colors.green
		check.Parent = made
	end
	made.Activated:Connect(function()
		selected = pet.uid
		if lastInventory then
			PetsPanel.renderInventory(lastInventory)
		end
	end)
	return made
end

function PetsPanel.renderInventory(inventory: PetsView.Inventory)
	lastInventory = inventory
	local grid = parts.grid
	if not grid then
		return
	end
	parts.summary.Text = string.format(TEXT.equipped, inventory.equipped, inventory.slots)
		.. "   " .. string.format(TEXT.bonus, NumberFormat.short(BigNum.fromNumber(inventory.total)))
	parts.footer.Text = if inventory.count == 0 then TEXT.empty else string.format(TEXT.inventory, inventory.count, inventory.limit)
	for _, child in grid:GetChildren() do
		if child:IsA("GuiButton") then
			child:Destroy()
		end
	end
	for order, pet in inventory.pets do
		tile(pet, order).Parent = grid
	end
	paintDetail()
end

local function buildInventory(): Frame
	local panel, body, close = Widgets.panel({ name = "PetsPanel", title = TEXT.title, color = LOOK.header, width = LOOK.width })
	close.Activated:Connect(function()
		PanelHost.close()
	end)
	local inner = LOOK.width - 56
	local top = Instance.new("Frame")
	top.Name = "Top"
	top.LayoutOrder = 1
	top.BackgroundTransparency = 1
	top.Size = UDim2.fromOffset(inner, 44)
	local topLayout = Widgets.list(top, Enum.FillDirection.Horizontal, 12)
	topLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	local summary = label("Summary", "", 17, INK, 1, top)
	local fill = Instance.new("UIFlexItem")
	fill.FlexMode = Enum.UIFlexMode.Fill
	fill.Parent = summary
	summary.TextXAlignment = Enum.TextXAlignment.Left
	local best = button("EquipBest", TEXT.equipBest, LOOK.equipBest, 170, function()
		emit("equipBest")
	end)
	best.LayoutOrder = 2
	best.Parent = top
	top.Parent = body

	local row = Instance.new("Frame")
	row.Name = "Content"
	row.LayoutOrder = 2
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromOffset(inner, LOOK.gridHeight)
	local rowLayout = Widgets.list(row, Enum.FillDirection.Horizontal, 16)
	rowLayout.VerticalAlignment = Enum.VerticalAlignment.Top
	rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	local grid = Instance.new("ScrollingFrame")
	grid.Name = "Grid"
	grid.LayoutOrder = 1
	grid.BackgroundTransparency = 1
	grid.BorderSizePixel = 0
	grid.Size = UDim2.fromOffset(inner - LOOK.detailWidth - 16, LOOK.gridHeight)
	grid.CanvasSize = UDim2.new()
	grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	grid.ScrollBarThickness = 6
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(LOOK.tileSize.X, LOOK.tileSize.Y)
	layout.CellPadding = UDim2.fromOffset(12, 12)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid
	Widgets.padding(grid, 8, 8, 8, 8)
	grid.Parent = row

	local detail = Instance.new("Frame")
	detail.Name = "Detail"
	detail.LayoutOrder = 2
	detail.BackgroundColor3 = Theme.colors.white
	detail.Size = UDim2.fromOffset(LOOK.detailWidth, 0)
	detail.AutomaticSize = Enum.AutomaticSize.Y
	Widgets.corner(detail, UDim.new(0, 18))
	Widgets.border(detail, 4)
	Widgets.padding(detail, 12, 12, 14, 14)
	Widgets.list(detail, Enum.FillDirection.Vertical, 8)
	local name = label("Name", "", 20, INK, 2, detail)
	local rarity = label("Rarity", "", 13, INK, 3, detail)
	local power = label("Power", "", 22, INK, 4, detail)
	local equipButton, equipCaption = button("Equip", TEXT.equip, LOOK.equip, 180, function()
		local inventory = lastInventory
		if not inventory or not selected then
			return
		end
		for _, pet in inventory.pets do
			if pet.uid == selected then
				emit(if pet.equipped then "unequip" else "equip", pet.uid)
			end
		end
	end)
	equipButton.LayoutOrder = 5
	equipButton.Parent = detail
	local sellButton, sellCaption = button("Sell", TEXT.sell, LOOK.sell, 180, function()
		if selected then
			emit("sell", selected)
		end
	end)
	sellButton.LayoutOrder = 6
	sellButton.Parent = detail
	detail.Parent = row
	row.Parent = body

	local footer = label("Footer", "", 13, Theme.colors.muted, 3, body, true)

	parts = {
		grid = grid,
		detail = detail,
		summary = summary,
		footer = footer,
		detailName = name,
		detailRarity = rarity,
		detailPower = power,
		equipButton = equipButton,
		equipCaption = equipCaption,
		sellCaption = sellCaption,
	}
	panel.Visible = false
	return panel
end

-- Fuser ------------------------------------------------------------------------

local fuserList: ScrollingFrame? = nil
local fuserEmpty: TextLabel? = nil

function PetsPanel.renderFuser(fusions: { PetsView.Fusion })
	local list = fuserList
	if not list then
		return
	end
	for _, child in list:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	if fuserEmpty then
		fuserEmpty.Visible = #fusions == 0
	end
	for order, fusion in fusions do
		local row = Instance.new("Frame")
		row.Name = `{fusion.species}_{fusion.tier}`
		row.LayoutOrder = order
		row.BackgroundColor3 = Theme.colors.white
		row.Size = UDim2.fromOffset(560, 62)
		Widgets.corner(row, UDim.new(0, 16))
		Widgets.border(row, 4)
		Widgets.padding(row, 10, 10)
		local layout = Widgets.list(row, Enum.FillDirection.Horizontal, 14)
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
		local ball = PetsPanel.ball(fusion.rarity, 42)
		ball.LayoutOrder = 1
		ball.Parent = row
		local tierName = TEXT.tiers[fusion.tier + 1] or ""
		local name = label("Name", fusion.name .. (if tierName ~= "" then " " .. tierName else "") .. `  ({fusion.count})`, 17, INK, 2, row)
		local fill = Instance.new("UIFlexItem")
		fill.FlexMode = Enum.UIFlexMode.Fill
		fill.Parent = name
		name.TextXAlignment = Enum.TextXAlignment.Left
		label("Into", string.format(TEXT.fuseInto, TEXT.tiers[fusion.into + 1] or "") .. "  " .. multiplierText(fusion.multiplier), 15, LOOK.fuser, 3, row)
		local fuse = button("Fuse", TEXT.fuse, LOOK.fuser, 110, function()
			emit("fuse", fusion.species, fusion.tier)
		end)
		fuse.LayoutOrder = 4
		fuse.Parent = row
		row.Parent = list
	end
end

local function buildFuser(): Frame
	local panel, body, close = Widgets.panel({ name = "FuserPanel", title = TEXT.fuserTitle, color = LOOK.fuser, width = 640 })
	close.Activated:Connect(function()
		PanelHost.close()
	end)
	label("Hint", TEXT.fuseHint, 13, Theme.colors.muted, 1, body, true)
	local list = Instance.new("ScrollingFrame")
	list.Name = "Fusions"
	list.LayoutOrder = 2
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Size = UDim2.fromOffset(584, 300)
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollBarThickness = 6
	local layout = Widgets.list(list, Enum.FillDirection.Vertical, 8)
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	Widgets.padding(list, 6, 6, 6, 6)
	list.Parent = body
	fuserEmpty = label("Empty", TEXT.fuseNone, 15, Theme.colors.muted, 3, body, true)
	fuserList = list
	panel.Visible = false
	return panel
end

-- Opening ------------------------------------------------------------------------

function PetsPanel.openInventory()
	if inventoryWindow then
		PanelHost.open(inventoryWindow)
	end
end

function PetsPanel.inventoryOpen(): boolean
	return inventoryWindow ~= nil and PanelHost.isOpen(inventoryWindow :: Frame)
end

function PetsPanel.openFuser(onClosed: (() -> ())?)
	if fuserWindow then
		PanelHost.open(fuserWindow, onClosed)
	end
end

function PetsPanel.closeFuser()
	if fuserWindow and PanelHost.isOpen(fuserWindow) then
		PanelHost.close()
	end
end

function PetsPanel.fuserOpen(): boolean
	return fuserWindow ~= nil and PanelHost.isOpen(fuserWindow :: Frame)
end

-- What is drawn, for tests.
function PetsPanel.texts(): { [string]: string }
	return {
		summary = if parts.summary then parts.summary.Text else "",
		footer = if parts.footer then parts.footer.Text else "",
		name = if parts.detailName then parts.detailName.Text else "",
		equip = if parts.equipCaption then parts.equipCaption.Text else "",
		sell = if parts.sellCaption then parts.sellCaption.Text else "",
		tiles = tostring(if parts.grid then #parts.grid:GetChildren() - 2 else 0), -- minus layout and padding
		fusions = tostring(if fuserList then #fuserList:GetChildren() - 2 else 0),
	}
end

function PetsPanel.build(): (Frame, Frame)
	selected = nil
	inventoryWindow = buildInventory()
	fuserWindow = buildFuser()
	return inventoryWindow :: Frame, fuserWindow :: Frame
end

function PetsPanel.init()
	PetsPanel.build()
end

return PetsPanel

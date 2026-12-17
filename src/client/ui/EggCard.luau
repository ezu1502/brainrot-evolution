--!strict
--[[
	The small card over an egg stand (canvas board 21, decided 2026-12-11):
	only on this player's screen and only near the stand, small so it never
	covers the view. It shows the egg's pets with their rarity colour and
	chance (pets never had are "???"; Secret never shows), the price, and the
	buttons Open 1 / 3 / 10 and Auto Hatch (paid: "R$" until owned).

	  EggCard.new(index, adornee) -> Card
	    card.render(egg, autoHatch: { owned, on })
	    card.setVisible(boolean)
	    card.destroy()
	    card.onOpen(callback(index, count)) / card.onAutoHatch(callback(index))
	    card.onUse(callback(index))   a paid egg's kept eggs (credits)
	    card.texts() -> { [string]: string }   (tests)

	A paid egg (Robux, Phase 9, canvas board 27) gets a taller card: one row
	per pet with its name, EXCLUSIVE for its own pets, the rarity and the
	exact chance (Secret included), a note that they add up to 100%, and
	"Open 1 - R$ 49" / "Open 3 - R$ 129"; "USE (n)" when eggs were kept.

	  EggCard.newScreen(index) -> Card   a paid egg's card in the middle of
	    the screen, over the SHOP (Phase 9), with a close button (it only
	    hides the card)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NumberFormat = require(ReplicatedStorage.Shared.core.NumberFormat)
local Pets = require(ReplicatedStorage.Shared.rules.Pets)
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local PetsView = require(script.Parent.Parent.state.PetsView)
local PetsPanel = require(script.Parent.PetsPanel)
local Theme = require(script.Parent.Theme)
local Store = require(script.Parent.Parent.platform.Store)
local Widgets = require(script.Parent.Widgets)

local LOOK = Theme.pets
local TEXT = Labels.pets
local INK = Theme.colors.ink

export type Card = {
	render: (egg: PetsView.Egg, autoHatch: { owned: boolean, on: boolean }) -> (),
	setVisible: (visible: boolean) -> (),
	destroy: () -> (),
	onOpen: (callback: (index: number, count: number) -> ()) -> (),
	onAutoHatch: (callback: (index: number) -> ()) -> (),
	onUse: (callback: (index: number) -> ()) -> (),
	texts: () -> { [string]: string },
}

local EggCard = {}

-- The paid egg's card (board 27): over its stand, or in the middle of the
-- screen (`onScreen`: the SHOP).
local function newPaid(index: number, adornee: BasePart?, onScreen: boolean?): Card
	local openListeners: { (number, number) -> () } = {}
	local useListeners: { (number) -> () } = {}
	local width = LOOK.paidCardWidth

	local gui: LayerCollector
	-- What takes the card's size: the billboard itself, or the frame
	-- holding the card on the screen.
	local sized: GuiObject? = nil
	if onScreen then
		local screen = Instance.new("ScreenGui")
		screen.Name = `EggScreen_{index}`
		screen.DisplayOrder = LOOK.paidScreenOrder
		screen.IgnoreGuiInset = true
		screen.ResetOnSpawn = false
		screen.Enabled = false
		local holder = Instance.new("Frame")
		holder.Name = "Holder"
		holder.Active = true
		holder.AnchorPoint = Vector2.new(0.5, 0.5)
		holder.Position = UDim2.fromScale(0.5, 0.5)
		holder.BackgroundTransparency = 1
		local scale = Instance.new("UIScale")
		scale.Scale = LOOK.paidScreenScale
		scale.Parent = holder
		holder.Parent = screen
		Widgets.autoScale(screen, function(s: number)
			scale.Scale = s * LOOK.paidScreenScale
		end)
		gui = screen
		sized = holder
	else
		local billboard = Instance.new("BillboardGui")
		billboard.Name = `EggCard_{index}`
		if adornee then
			billboard.Adornee = adornee
		end
		billboard.StudsOffsetWorldSpace = Vector3.new(0, 11, 0)
		billboard.AlwaysOnTop = true
		billboard.Active = true
		billboard.ResetOnSpawn = false
		billboard.Enabled = false
		gui = billboard
	end

	local frame = Instance.new("Frame")
	frame.Name = "Card"
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Theme.colors.cream
	Widgets.corner(frame, UDim.new(0, 16))
	Widgets.border(frame, 4)
	frame.Parent = sized or gui

	local headerColor = LOOK.eggHeaders[index] or LOOK.eggHeaders[1]
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 32)
	header.BackgroundColor3 = headerColor
	Widgets.corner(header, UDim.new(0, 16))
	header.Parent = frame
	local title = Widgets.text({ name = "Title", text = "", size = 17, stroke = Theme.stroke.small })
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.new(0.5, 0, 0.5, -1)
	title.ZIndex = 2
	title.Parent = header
	if onScreen then
		local close = Instance.new("TextButton")
		close.Name = "Close"
		close.AutoButtonColor = false
		close.AnchorPoint = Vector2.new(0.5, 0.5)
		close.Position = UDim2.new(1, -4, 0, 4)
		close.Size = UDim2.fromOffset(34, 34)
		close.BackgroundColor3 = Theme.colors.tomato
		close.Font = Theme.font
		close.Text = "X"
		close.TextSize = 17
		close.TextColor3 = Theme.colors.white
		close.ZIndex = 3
		Widgets.corner(close, UDim.new(0.5, 0))
		Widgets.border(close, 3)
		Widgets.pressable(close)
		close.Activated:Connect(function()
			gui.Enabled = false
		end)
		close.Parent = header
	end

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromOffset(0, 32)
	body.Size = UDim2.new(1, 0, 1, -32)
	Widgets.padding(body, 10, 10, 6, 8)
	Widgets.list(body, Enum.FillDirection.Vertical, 4)
	body.Parent = frame

	local rows = Widgets.group("Pets")
	rows.LayoutOrder = 1
	Widgets.list(rows, Enum.FillDirection.Vertical, 2)
	rows.Parent = body

	local note = Widgets.text({ name = "Note", text = TEXT.paidNote, size = 10, color = Theme.colors.muted, bold = true })
	note.LayoutOrder = 2
	note.Parent = body

	local buttons = Widgets.group("Buttons")
	buttons.LayoutOrder = 3
	Widgets.list(buttons, Enum.FillDirection.Horizontal, 6)
	buttons.Parent = body

	local openButtons: { [number]: TextButton } = {}
	local useButton: TextButton? = nil
	local useCaption: TextLabel? = nil
	local built = false

	local function build(egg: PetsView.Egg)
		if built then
			return
		end
		built = true
		local rowWidth = width - 20
		for order, entry in egg.entries do
			local row = Instance.new("Frame")
			row.Name = entry.species
			row.LayoutOrder = order
			row.BackgroundTransparency = 1
			row.Size = UDim2.fromOffset(rowWidth, LOOK.paidRowHeight)
			local list = Widgets.list(row, Enum.FillDirection.Horizontal, 6)
			list.HorizontalAlignment = Enum.HorizontalAlignment.Left
			local ball = PetsPanel.ball(entry.rarity, LOOK.paidRowHeight - 4)
			ball.LayoutOrder = 1
			ball.Parent = row
			local name = Widgets.text({ name = "Name", text = entry.name or "", size = 12, color = INK, bold = true })
			name.LayoutOrder = 2
			name.Parent = row
			if entry.exclusive then
				local tag = Widgets.text({ name = "Exclusive", text = TEXT.exclusive, size = 9, color = Theme.colors.paleGold })
				tag.LayoutOrder = 3
				tag.BackgroundColor3 = INK
				tag.BackgroundTransparency = 0
				Widgets.corner(tag, UDim.new(0.5, 0))
				Widgets.padding(tag, 6, 6, 1, 1)
				tag.Parent = row
			end
			local rarityColor = (Theme.rarities :: any)[entry.rarity] or INK
			local rarity = Widgets.text({ name = "Rarity", text = string.upper((Labels.rarities :: any)[entry.rarity] or entry.rarity), size = 10, color = rarityColor, stroke = Theme.stroke.small })
			rarity.LayoutOrder = 4
			rarity.Parent = row
			local chance = Widgets.text({ name = "Chance", text = `{entry.chance}%`, size = 12, color = INK, bold = true })
			chance.LayoutOrder = 5
			chance.Parent = row
			row.Parent = rows
		end
		for order, open in egg.opens do
			local made, _, caption = Widgets.button({
				name = `Open{open.count}`,
				size = Vector2.new(116, 32),
				color = LOOK.paidOpen,
				text = string.format(TEXT.openPaid, open.count, Store.priceText(open.key or "")),
				textSize = 12,
				radius = 10,
				border = 3,
			})
			local _ = caption
			made.LayoutOrder = order
			made.Activated:Connect(function()
				for _, callback in openListeners do
					callback(index, open.count)
				end
			end)
			made.Parent = buttons
			openButtons[open.count] = made
		end
		local made, _, caption = Widgets.button({
			name = "Use",
			size = Vector2.new(64, 32),
			color = Theme.colors.magenta,
			text = "",
			textSize = 12,
			radius = 10,
			border = 3,
		})
		made.LayoutOrder = #egg.opens + 1
		made.Visible = false
		made.Activated:Connect(function()
			for _, callback in useListeners do
				callback(index)
			end
		end)
		made.Parent = buttons
		useButton, useCaption = made, caption
		local height = 32 + 14 + #egg.entries * (LOOK.paidRowHeight + 2) + 4 + 26 + 4 + 32
		local holder = sized
		if holder then
			holder.Size = UDim2.fromOffset(width, height)
		else
			(gui :: BillboardGui).Size = UDim2.fromOffset(width, height)
		end
	end

	local self = {}

	function self.render(egg: PetsView.Egg, _autoHatch: { owned: boolean, on: boolean })
		build(egg)
		title.Text = egg.name
		for _, open in egg.opens do
			local made = openButtons[open.count]
			if made then
				made.BackgroundColor3 = if open.affordable then LOOK.paidOpen else Theme.colors.disabled
			end
		end
		local credits = egg.credits or 0
		if useButton and useCaption then
			useButton.Visible = credits > 0
			useCaption.Text = string.format(TEXT.useKept, credits)
		end
	end

	function self.setVisible(visible: boolean)
		gui.Enabled = visible
	end

	function self.destroy()
		gui:Destroy()
	end

	function self.onOpen(callback: (number, number) -> ())
		table.insert(openListeners, callback)
	end

	function self.onAutoHatch(_callback: (number) -> ()) end

	function self.onUse(callback: (number) -> ())
		table.insert(useListeners, callback)
	end

	function self.texts(): { [string]: string }
		local result: { [string]: string } = { title = title.Text, note = note.Text }
		local lines: { { order: number, text: string } } = {}
		for _, row in rows:GetChildren() do
			if row:IsA("Frame") then
				local parts = {}
				for _, part in { "Name", "Exclusive", "Rarity", "Chance" } do
					local label = row:FindFirstChild(part)
					if label and label:IsA("TextLabel") then
						table.insert(parts, label.Text)
					end
				end
				table.insert(lines, { order = row.LayoutOrder, text = table.concat(parts, " ") })
			end
		end
		table.sort(lines, function(a: { order: number, text: string }, b: { order: number, text: string }): boolean
			return a.order < b.order
		end)
		for order, line in lines do
			result[`row{order}`] = line.text
		end
		result.pets = tostring(#lines)
		for count, button in openButtons do
			local caption = button:FindFirstChild("Text", true)
			result[`open{count}`] = if caption and caption:IsA("TextLabel") then caption.Text else ""
		end
		result.use = if useButton and useButton.Visible and useCaption then useCaption.Text else ""
		return result
	end

	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer and localPlayer:FindFirstChildOfClass("PlayerGui")
	gui.Parent = playerGui or nil
	return (self :: any) :: Card
end

function EggCard.newScreen(index: number): Card
	local egg = Pets.default.eggAt(index)
	assert(egg and Pets.default.isPaidEgg(egg), "EggCard.newScreen: only a paid egg")
	return newPaid(index, nil, true)
end

function EggCard.new(index: number, adornee: BasePart?): Card
	local egg = Pets.default.eggAt(index)
	if egg and Pets.default.isPaidEgg(egg) then
		return newPaid(index, adornee)
	end
	local openListeners: { (number, number) -> () } = {}
	local autoListeners: { (number) -> () } = {}

	local gui = Instance.new("BillboardGui")
	gui.Name = `EggCard_{index}`
	if adornee then
		gui.Adornee = adornee
	end
	gui.Size = UDim2.fromOffset(LOOK.eggCardWidth, LOOK.eggCardHeight)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 9, 0)
	gui.AlwaysOnTop = true
	gui.Active = true
	gui.ResetOnSpawn = false
	gui.Enabled = false

	local frame = Instance.new("Frame")
	frame.Name = "Card"
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Theme.colors.cream
	Widgets.corner(frame, UDim.new(0, 16))
	Widgets.border(frame, 4)
	frame.Parent = gui

	-- The coloured band on top, like the panels' headers (user, 2026-12-12).
	local headerColor = LOOK.eggHeaders[index] or LOOK.eggHeaders[1]
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 32)
	header.BackgroundColor3 = headerColor
	Widgets.corner(header, UDim.new(0, 16))
	header.Parent = frame
	local square = Instance.new("Frame")
	square.Name = "Square"
	square.AnchorPoint = Vector2.new(0, 1)
	square.Position = UDim2.fromScale(0, 1)
	square.Size = UDim2.fromScale(1, 0.5)
	square.BackgroundColor3 = headerColor
	square.BorderSizePixel = 0
	square.Parent = header
	local rule = Instance.new("Frame")
	rule.Name = "Rule"
	rule.AnchorPoint = Vector2.new(0, 1)
	rule.Position = UDim2.fromScale(0, 1)
	rule.Size = UDim2.new(1, 0, 0, 3)
	rule.BackgroundColor3 = INK
	rule.BorderSizePixel = 0
	rule.ZIndex = 2
	rule.Parent = header
	local title = Widgets.text({ name = "Title", text = "", size = 17, stroke = Theme.stroke.small })
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.new(0.5, 0, 0.5, -1)
	title.ZIndex = 2
	title.Parent = header

	local card = Instance.new("Frame")
	card.Name = "Body"
	card.BackgroundTransparency = 1
	card.Position = UDim2.fromOffset(0, 32)
	card.Size = UDim2.new(1, 0, 1, -32)
	Widgets.padding(card, 8, 8, 6, 6)
	Widgets.list(card, Enum.FillDirection.Vertical, 6)
	card.Parent = frame

	local pets = Widgets.group("Pets")
	pets.LayoutOrder = 2
	Widgets.list(pets, Enum.FillDirection.Horizontal, 6)
	pets.Parent = card

	local buttons = Widgets.group("Buttons")
	buttons.LayoutOrder = 3
	Widgets.list(buttons, Enum.FillDirection.Horizontal, 5)
	buttons.Parent = card

	local openButtons: { [number]: TextButton } = {}
	local autoButton: TextButton? = nil
	local autoCaption: TextLabel? = nil

	local function makeButton(name: string, text: string, width: number, action: () -> ()): (TextButton, TextLabel)
		local made, _, caption = Widgets.button({
			name = name,
			size = Vector2.new(width, 30),
			color = Theme.colors.cyan,
			text = text,
			textSize = 12,
			radius = 10,
			border = 3,
		})
		made.Activated:Connect(function()
			action()
		end)
		made.Parent = buttons
		return made, caption
	end

	local function emitOpen(count: number)
		for _, callback in openListeners do
			callback(index, count)
		end
	end

	local built = false
	local function buildButtons(egg: PetsView.Egg)
		if built then
			return
		end
		built = true
		for order, open in egg.opens do
			local made = makeButton(`Open{open.count}`, string.format(TEXT.openCount, open.count), 62, function()
				emitOpen(open.count)
			end)
			made.LayoutOrder = order
			openButtons[open.count] = made
		end
		local made, caption = makeButton("AutoHatch", TEXT.autoHatch, 84, function()
			for _, callback in autoListeners do
				callback(index)
			end
		end)
		made.LayoutOrder = #egg.opens + 1
		autoButton, autoCaption = made, caption
	end

	local self = {}

	function self.render(egg: PetsView.Egg, autoHatch: { owned: boolean, on: boolean })
		buildButtons(egg)
		title.Text = `{egg.name} - 🏆 {NumberFormat.short(egg.price)}`
		for _, child in pets:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		for order, entry in egg.entries do
			local column = Widgets.group(entry.species)
			column.LayoutOrder = order
			Widgets.list(column, Enum.FillDirection.Vertical, 1)
			local ball = PetsPanel.ball(if entry.name then entry.rarity else "", 26)
			if entry.name == nil then
				ball.BackgroundColor3 = (Theme.rarities :: any)[entry.rarity] or LOOK.hidden
				ball.BackgroundTransparency = 0.55
				local mark = Widgets.text({ name = "Hidden", text = "?", size = 14, color = INK })
				mark.AnchorPoint = Vector2.new(0.5, 0.5)
				mark.Position = UDim2.fromScale(0.5, 0.5)
				mark.Parent = ball
			end
			ball.LayoutOrder = 1
			ball.Parent = column
			local chance = string.format("%.3g%%", entry.chance)
			local caption = Widgets.text({ name = "Chance", text = chance, size = 10, color = INK, bold = true })
			caption.LayoutOrder = 2
			caption.Parent = column
			column.Parent = pets
		end
		for _, open in egg.opens do
			local made = openButtons[open.count]
			if made then
				made.BackgroundColor3 = if open.affordable then Theme.colors.cyan else Theme.colors.disabled
			end
		end
		if autoButton and autoCaption then
			autoButton.BackgroundColor3 = if autoHatch.on then Theme.colors.green else (if autoHatch.owned then Theme.colors.cyan else Theme.colors.disabled)
			autoCaption.Text = if autoHatch.owned then TEXT.autoHatch .. (if autoHatch.on then " ON" else "") else `{TEXT.autoHatch} {Store.priceText("autoHatch")}`
		end
	end

	function self.setVisible(visible: boolean)
		gui.Enabled = visible
	end

	function self.destroy()
		gui:Destroy()
	end

	function self.onOpen(callback: (number, number) -> ())
		table.insert(openListeners, callback)
	end

	function self.onAutoHatch(callback: (number) -> ())
		table.insert(autoListeners, callback)
	end

	function self.onUse(_callback: (number) -> ()) end

	function self.texts(): { [string]: string }
		local result: { [string]: string } = { title = title.Text, auto = if autoCaption then autoCaption.Text else "" }
		local hidden = 0
		for _, child in pets:GetDescendants() do
			if child.Name == "Hidden" then
				hidden += 1
			end
		end
		result.hidden = tostring(hidden)
		result.pets = tostring(#pets:GetChildren() - 1)
		return result
	end

	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer and localPlayer:FindFirstChildOfClass("PlayerGui")
	gui.Parent = playerGui or nil
	return (self :: any) :: Card
end

return table.freeze(EggCard)

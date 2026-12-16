--!strict
--[[
	The "You Died!" screen (canvas board 12): the world darkened behind a
	card with the Stage and the enemies left, and three choices:
	  RETURN            back to the spawn (free)
	  REVIVE            back on the spot with full health (paid)
	  CLEAR THIS STAGE  the rest of the horde defeated (paid)
	The paid ones show their price; the server decides whether the player
	may have them (free only in the test experience until monetization).
	The screen takes every click while open, so nothing reaches the world.

	  DeathScreen.show(stage, enemiesLeft)
	  DeathScreen.hide()
	  DeathScreen.onChoice(callback(choice))   "return" | "revive" | "clear"
	  DeathScreen.build() -> ScreenGui         (exposed for tests)

	Looks in Theme.combat, texts in Labels.death.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)
local Store = require(script.Parent.Parent.platform.Store)

export type Choice = "return" | "revive" | "clear"

local LOOK = Theme.combat
local TEXT = Labels.death

local DeathScreen = {}

local screen: ScreenGui? = nil
local subtitle: TextLabel? = nil
local listeners: { (choice: Choice) -> () } = {}
local buttons: { [Choice]: TextButton } = {}

local function choose(choice: Choice)
	for _, listener in listeners do
		listener(choice)
	end
end

-- priceKey: the Robux product the choice is (Phase 9), its price shown.
local function choiceButton(choice: Choice, text: string, color: Color3, width: number, height: number, priceKey: string?): TextButton
	local price = priceKey ~= nil
	local button = Instance.new("TextButton")
	button.Name = choice
	button.Text = ""
	button.AutoButtonColor = false
	button.Size = UDim2.fromOffset(width, height)
	button.BackgroundColor3 = color
	Widgets.corner(button, UDim.new(0, 16))
	Widgets.border(button, 4)
	Widgets.shade(button, 7 / height)
	Widgets.list(button, Enum.FillDirection.Vertical, 4)
	local label = Widgets.text({ name = "Text", text = text, size = if price then 17 else 24, stroke = Theme.stroke.small })
	label.LayoutOrder = 1
	label.Parent = button
	if price then
		local chip = Widgets.text({ name = "Price", text = Store.priceText(priceKey :: string), size = 13, color = Theme.colors.paleGold })
		chip.LayoutOrder = 2
		chip.BackgroundColor3 = Theme.colors.ink
		chip.BackgroundTransparency = 0
		Widgets.corner(chip, UDim.new(0.5, 0))
		Widgets.padding(chip, 10, 10, 3, 3)
		chip.Parent = button
	end
	Widgets.pressable(button)
	button.Activated:Connect(function()
		choose(choice)
	end)
	buttons[choice] = button
	return button
end

function DeathScreen.build(): ScreenGui
	table.clear(buttons)
	local gui = Instance.new("ScreenGui")
	gui.Name = "DeathScreen"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 55 -- over the HUD and panels, under DataGate
	gui.Enabled = false

	-- A button, so a click outside the card is taken and never reaches the world.
	local backdrop = Instance.new("TextButton")
	backdrop.Name = "Backdrop"
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.BackgroundColor3 = Theme.colors.backdrop
	backdrop.BackgroundTransparency = LOOK.deathBackdrop
	backdrop.BorderSizePixel = 0
	backdrop.Parent = gui

	local width = LOOK.deathWidth
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(width, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.BackgroundColor3 = Theme.colors.cream
	card.ClipsDescendants = true
	Widgets.corner(card, UDim.new(0, 24))
	Widgets.border(card, 6)
	Widgets.list(card, Enum.FillDirection.Vertical, 0)
	local scale = Instance.new("UIScale")
	scale.Parent = card
	card.Parent = gui
	Widgets.autoScale(gui, function(s: number)
		scale.Scale = s
	end)

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.LayoutOrder = 1
	header.Size = UDim2.new(1, 0, 0, 80)
	header.BackgroundColor3 = Theme.colors.tomato
	header.BorderSizePixel = 0
	Widgets.list(header, Enum.FillDirection.Horizontal, 0)
	header.Parent = card
	local title = Widgets.text({ name = "Title", text = TEXT.title, size = 44, stroke = Theme.stroke.large })
	title.Parent = header

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.LayoutOrder = 2
	body.BackgroundTransparency = 1
	body.Size = UDim2.fromOffset(width, 0)
	body.AutomaticSize = Enum.AutomaticSize.Y
	Widgets.padding(body, 32, 32, 22, 28)
	Widgets.list(body, Enum.FillDirection.Vertical, 14)
	body.Parent = card

	local line = Widgets.text({ name = "Subtitle", text = "", size = 17, color = Theme.colors.muted, bold = true })
	line.LayoutOrder = 1
	line.Parent = body

	local inner = width - 64
	local returnButton = choiceButton("return", TEXT.returnButton, Theme.colors.gold, inner, 60, nil)
	returnButton.LayoutOrder = 2
	returnButton.Parent = body

	local row = Instance.new("Frame")
	row.Name = "Paid"
	row.LayoutOrder = 3
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromOffset(inner, 78)
	Widgets.list(row, Enum.FillDirection.Horizontal, 14)
	row.Parent = body
	local half = (inner - 14) / 2
	local revive = choiceButton("revive", TEXT.revive, Theme.colors.magenta, half, 78, "revive")
	revive.LayoutOrder = 1
	revive.Parent = row
	local clear = choiceButton("clear", TEXT.clear, Theme.colors.cyan, half, 78, "clearStage")
	clear.LayoutOrder = 2
	clear.Parent = row

	screen = gui
	subtitle = line
	return gui
end

function DeathScreen.show(stage: number, enemiesLeft: number)
	local gui, line = screen, subtitle
	assert(gui and line, "DeathScreen.show before build")
	line.Text = string.format(TEXT.enemiesLeft, stage, enemiesLeft)
	gui.Enabled = true
end

function DeathScreen.hide()
	if screen then
		screen.Enabled = false
	end
end

function DeathScreen.isOpen(): boolean
	return screen ~= nil and (screen :: ScreenGui).Enabled
end

function DeathScreen.button(choice: Choice): TextButton?
	return buttons[choice]
end

function DeathScreen.onChoice(callback: (choice: Choice) -> ())
	table.insert(listeners, callback)
end

function DeathScreen.init()
	local gui = DeathScreen.build()
	gui.Parent = (Players.LocalPlayer :: Player):FindFirstChildOfClass("PlayerGui")
end

return DeathScreen

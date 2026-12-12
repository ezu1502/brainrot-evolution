--!strict
--[[
	The pet moments on screen (Phase 7):
	  * the reveal after opening eggs: "You got Pet 4!" (or "You got 10
	    pets!") over the pets in a grid, each with its rarity colour; it goes
	    away by itself or with a click;
	  * the announcement of someone's big roll: "Ezu got a MYTHIC pet:
	    Pet 5!" in a small band at the top, in the rarity's colour; a Secret's
	    name stays "?????".

	  PetMoments.reveal(pets: { { name, rarity, tier } })
	  PetMoments.announce(who, rarity, item?)
	  PetMoments.texts() -> { reveal, announce }   (tests)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Labels = require(ReplicatedStorage.Shared.content.Labels)
local PetsPanel = require(script.Parent.PetsPanel)
local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)

local LOOK = Theme.pets
local TEXT = Labels.pets

local PetMoments = {}

local revealGui: ScreenGui? = nil
local revealTitle: TextLabel? = nil
local revealGrid: Frame? = nil
local announceGui: ScreenGui? = nil
local announceText: TextLabel? = nil
local revealToken, announceToken = 0, 0

function PetMoments.build(): (ScreenGui, ScreenGui)
	local gui = Instance.new("ScreenGui")
	gui.Name = "PetReveal"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 60
	gui.Enabled = false
	local shade = Instance.new("TextButton")
	shade.Name = "Shade"
	shade.Text = ""
	shade.AutoButtonColor = false
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundColor3 = Theme.colors.backdrop
	shade.BackgroundTransparency = 0.45
	shade.Activated:Connect(function()
		gui.Enabled = false
	end)
	shade.Parent = gui
	local column = Widgets.group("Column")
	column.AnchorPoint = Vector2.new(0.5, 0.5)
	column.Position = UDim2.fromScale(0.5, 0.5)
	Widgets.list(column, Enum.FillDirection.Vertical, 16)
	column.Parent = gui
	local title = Widgets.text({ name = "Title", text = "", size = 40, color = Theme.colors.gold, stroke = Theme.stroke.large })
	title.LayoutOrder = 1
	title.Parent = column
	local grid = Instance.new("Frame")
	grid.Name = "Grid"
	grid.LayoutOrder = 2
	grid.BackgroundTransparency = 1
	grid.Size = UDim2.fromOffset(560, 0)
	grid.AutomaticSize = Enum.AutomaticSize.Y
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(100, 110)
	layout.CellPadding = UDim2.fromOffset(12, 12)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid
	grid.Parent = column

	local band = Instance.new("ScreenGui")
	band.Name = "PetAnnouncements"
	band.ResetOnSpawn = false
	band.DisplayOrder = 40
	band.Enabled = false
	local text = Widgets.text({ name = "Text", text = "", size = 20, stroke = Theme.stroke.small })
	text.AnchorPoint = Vector2.new(0.5, 0)
	text.Position = UDim2.new(0.5, 0, 0, 96)
	text.Parent = band

	revealGui, revealTitle, revealGrid = gui, title, grid
	announceGui, announceText = band, text
	return gui, band
end

function PetMoments.reveal(pets: { { name: string, rarity: string, tier: number } })
	local gui, title, grid = revealGui, revealTitle, revealGrid
	if not gui or not title or not grid then
		return
	end
	title.Text = if #pets == 1 then string.format(TEXT.youGot, pets[1].name) else string.format(TEXT.youGotMany, #pets)
	for _, child in grid:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for order, pet in pets do
		local cell = Widgets.group(`Pet{order}`)
		cell.LayoutOrder = order
		Widgets.list(cell, Enum.FillDirection.Vertical, 4)
		local ball = PetsPanel.ball(pet.rarity, 56)
		ball.LayoutOrder = 1
		ball.Parent = cell
		local name = Widgets.text({ name = "Name", text = pet.name, size = 14, stroke = Theme.stroke.small })
		name.LayoutOrder = 2
		name.Parent = cell
		local rarity = Widgets.text({
			name = "Rarity",
			text = string.upper((Labels.rarities :: any)[pet.rarity] or pet.rarity),
			size = 12,
			color = (Theme.rarities :: any)[pet.rarity],
			stroke = 2,
		})
		rarity.LayoutOrder = 3
		rarity.Parent = cell
		cell.Parent = grid
	end
	gui.Enabled = true
	revealToken += 1
	local mine = revealToken
	task.delay(LOOK.revealDuration, function()
		if revealToken == mine and revealGui then
			revealGui.Enabled = false
		end
	end)
end

function PetMoments.announce(who: string, rarity: string, item: string?)
	local gui, text = announceGui, announceText
	if not gui or not text then
		return
	end
	text.Text = string.format(TEXT.lucky, who, string.upper((Labels.rarities :: any)[rarity] or rarity), item or TEXT.luckyHidden)
	text.TextColor3 = if rarity == "secret" then Theme.colors.white else ((Theme.rarities :: any)[rarity] or Theme.colors.white)
	gui.Enabled = true
	announceToken += 1
	local mine = announceToken
	task.delay(LOOK.announceDuration, function()
		if announceToken == mine and announceGui then
			announceGui.Enabled = false
		end
	end)
end

function PetMoments.texts(): { [string]: string }
	return {
		reveal = if revealTitle then revealTitle.Text else "",
		announce = if announceText then announceText.Text else "",
	}
end

function PetMoments.init()
	local reveal, band = PetMoments.build()
	local playerGui = (Players.LocalPlayer :: Player):FindFirstChildOfClass("PlayerGui")
	reveal.Parent = playerGui
	band.Parent = playerGui
end

return PetMoments

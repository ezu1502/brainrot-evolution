--!strict
--[[
	The pet moments on screen (Phase 7):
	  * the egg opening (decided 2026-12-12): the screen darkens a little, the
	    egg (in its stand's colour) wobbles faster and faster for about 1 s
	    and pops in a flash; Mythic and Secret shake harder, flash bigger and
	    last longer; one animation for Open 3 / 10; short with Auto Hatch;
	    a click skips it;
	  * the reveal after opening eggs: "You got Pet 4!" (or "You got 10
	    pets!") over the pets in a grid, each with its rarity colour; it goes
	    away by itself or with a click;
	  * the announcement of someone's big roll: "Ezu got a MYTHIC pet:
	    Wise Unicorn!" in a small band at the top, in the rarity's colour; a Secret's
	    name stays "?????".

	  PetMoments.hatch(color, pets, quick)   the opening, then the reveal
	  PetMoments.reveal(pets: { { name, rarity, tier } })
	  PetMoments.announce(who, rarity, item?, kind?)   kind "pet" (default)
	                                   or "title"
	  PetMoments.texts() -> { reveal, announce }   (tests)
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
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
local eggFrame: Frame? = nil
local flashFrame: Frame? = nil
local hatchToken = 0
local skipped = 0 -- the hatch a click asked to skip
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
		if eggFrame and eggFrame.Visible then
			skipped = hatchToken -- skips the opening: straight to the reveal
			return
		end
		gui.Enabled = false
	end)
	shade.Parent = gui

	-- The egg of the opening, and its flash.
	local egg = Instance.new("Frame")
	egg.Name = "Egg"
	egg.AnchorPoint = Vector2.new(0.5, 0.5)
	egg.Position = UDim2.fromScale(0.5, 0.5)
	egg.Size = UDim2.fromOffset(LOOK.eggSize.X, LOOK.eggSize.Y)
	egg.Visible = false
	egg.ZIndex = 5
	local eggCorner = Instance.new("UICorner")
	eggCorner.CornerRadius = UDim.new(0.5, 0)
	eggCorner.Parent = egg
	Widgets.border(egg, 6)
	Widgets.shade(egg, 0.22)
	local eggScale = Instance.new("UIScale")
	eggScale.Name = "Pop"
	eggScale.Parent = egg
	egg.Parent = gui
	local flash = Instance.new("Frame")
	flash.Name = "Flash"
	flash.AnchorPoint = Vector2.new(0.5, 0.5)
	flash.Position = UDim2.fromScale(0.5, 0.5)
	flash.Size = UDim2.fromOffset(40, 40)
	flash.BackgroundColor3 = Theme.colors.white
	flash.Visible = false
	flash.ZIndex = 6
	local flashCorner = Instance.new("UICorner")
	flashCorner.CornerRadius = UDim.new(0.5, 0)
	flashCorner.Parent = flash
	flash.Parent = gui
	eggFrame, flashFrame = egg, flash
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

-- Plays a tween and waits for it, unless the opening was skipped meanwhile.
local function play(object: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?, mine: number): boolean
	if hatchToken ~= mine or skipped == mine then
		return false
	end
	local tween = TweenService:Create(object, TweenInfo.new(seconds, style or Enum.EasingStyle.Sine), goal)
	tween:Play()
	local started = os.clock()
	while os.clock() - started < seconds do
		if hatchToken ~= mine or skipped == mine then
			tween:Cancel()
			return false
		end
		task.wait()
	end
	return true
end

-- The opening: the egg wobbles faster and faster and pops, then the reveal.
function PetMoments.hatch(color: Color3, pets: { { name: string, rarity: string, tier: number } }, quick: boolean)
	local gui, egg, flash = revealGui, eggFrame, flashFrame
	if not gui or not egg or not flash then
		PetMoments.reveal(pets)
		return
	end
	local big = false
	for _, pet in pets do
		if pet.rarity == "mythic" or pet.rarity == "secret" then
			big = true
		end
	end
	hatchToken += 1
	local mine = hatchToken
	revealToken += 1 -- a reveal still showing goes away
	if revealTitle then
		revealTitle.Text = ""
	end
	if revealGrid then
		for _, child in revealGrid:GetChildren() do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
	end
	egg.BackgroundColor3 = color
	egg.Rotation = 0
	egg.Visible = true
	local pop = egg:FindFirstChild("Pop") :: UIScale
	pop.Scale = 1
	flash.Visible = false
	gui.Enabled = true
	task.spawn(function()
		local total = if quick then LOOK.hatchQuick else (if big then LOOK.hatchBigDuration else LOOK.hatchDuration)
		local wobbles = if quick then 2 else LOOK.hatchWobbles
		local angle = if big then LOOK.hatchAngleBig else LOOK.hatchAngle
		-- Each wobble a little faster than the one before (weights 1..n, reversed).
		local weights, sum = {}, 0
		for i = 1, wobbles do
			weights[i] = wobbles - i + 1
			sum += weights[i]
		end
		local ok = true
		for i = 1, wobbles do
			local seconds = total * 0.8 * weights[i] / sum
			local side = if i % 2 == 1 then 1 else -1
			ok = play(egg, seconds, { Rotation = side * angle * (0.6 + 0.4 * i / wobbles) }, Enum.EasingStyle.Sine, mine)
			if not ok then
				break
			end
		end
		if ok then
			ok = play(pop, total * 0.2, { Scale = 1.25 }, Enum.EasingStyle.Back, mine)
		end
		if hatchToken ~= mine then
			return -- a newer opening took over the egg
		end
		egg.Visible = false
		if not ok then
			-- Skipped with a click: the reveal right away.
			PetMoments.reveal(pets)
			return
		end
		-- The flash: a circle that grows and fades.
		local rare = pets[1] and (Theme.rarities :: any)[pets[1].rarity] or Theme.colors.white
		flash.BackgroundColor3 = if big then rare else Theme.colors.white
		flash.BackgroundTransparency = 0
		flash.Size = UDim2.fromOffset(40, 40)
		flash.Visible = true
		local reach = if big then 700 else 380
		TweenService:Create(flash, TweenInfo.new(if big then 0.5 else 0.3, Enum.EasingStyle.Quad), {
			Size = UDim2.fromOffset(reach, reach),
			BackgroundTransparency = 1,
		}):Play()
		PetMoments.reveal(pets)
	end)
end

function PetMoments.announce(who: string, rarity: string, item: string?, kind: string?)
	local gui, text = announceGui, announceText
	if not gui or not text then
		return
	end
	local format = if kind == "title" then Labels.titles.lucky else TEXT.lucky
	text.Text = string.format(format, who, string.upper((Labels.rarities :: any)[rarity] or rarity), item or TEXT.luckyHidden)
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

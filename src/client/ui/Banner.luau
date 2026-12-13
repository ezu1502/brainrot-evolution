--!strict
--[[
	A short announcement at the top of the screen, under the Stage panel
	(canvas boards 11 and 13):
	  Banner.stageClear(stage, trophies, nextStage?)
	      "STAGE 3 CLEAR!"  /  "Stage 4 unlocked  -  Return Pad: +26 Trophies"
	  Banner.trophies(amount, stage, multiplier)
	      "+26"  /  "TROPHIES"  /  "Stage 3  -  Return Pad x1"
	  Banner.bossDefeated(amount, stage, padReward)
	      "BOSS DEFEATED!"  /  "+343 Trophies now"
	      /  "Stage 10 clear  -  Return Pad: +687 Trophies"
	  Banner.titleUnlocked(name, multiplier)
	      "New best title: <name>!"  /  "x1.6 Power"  (Phase 7)
	  Banner.trailUnlocked(name, multiplier, titleLuck)
	      "Unlocked trail: <name>!"  /  "x1.2 Power  -  x1.05 Title Luck"
	  Banner.showsBoss(stage) -> boolean   a boss banner of that Stage is up
	      (its Stage clear needs no banner of its own)
	A new banner replaces the one on screen. It never takes clicks.

	  Banner.build() -> ScreenGui   (exposed for tests; init builds it)
	Looks in Theme.journey, texts in Labels.journey.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local NumberFormat = require(ReplicatedStorage.Shared.core.NumberFormat)
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)

local LOOK = Theme.journey
local TEXT = Labels.journey

local Banner = {}

type Parts = { gui: ScreenGui, pop: UIScale, title: TextLabel, subtitle: TextLabel, chip: TextLabel }

local parts: Parts? = nil
local token = 0
local bossStage: number? = nil -- the Stage of the boss banner on screen

function Banner.build(): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "Banner"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = 20 -- over the HUD, under panels
	gui.Enabled = false

	local frame = Widgets.group("Content")
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.new(0.5, 0, 0, LOOK.bannerTop)
	Widgets.list(frame, Enum.FillDirection.Vertical, 2)
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	local pop = Instance.new("UIScale")
	pop.Name = "Pop"
	-- Two scales multiply: one follows the screen, the other pops.
	local inner = Widgets.group("Inner")
	Widgets.list(inner, Enum.FillDirection.Vertical, 2)
	pop.Parent = inner
	inner.Parent = frame
	frame.Parent = gui
	Widgets.autoScale(gui, function(s: number)
		scale.Scale = s
		frame.Position = UDim2.new(0.5, 0, 0, LOOK.bannerTop * s)
	end)

	local title = Widgets.text({ name = "Title", text = "", size = LOOK.clearTitleSize, stroke = Theme.stroke.large })
	title.LayoutOrder = 1
	title.Parent = inner
	local subtitle = Widgets.text({ name = "Subtitle", text = "", size = 20, stroke = Theme.stroke.small })
	subtitle.LayoutOrder = 2
	subtitle.Parent = inner
	local chip = Widgets.text({ name = "Chip", text = "", size = 14, color = Theme.colors.paleGold })
	chip.LayoutOrder = 3
	chip.BackgroundColor3 = Theme.colors.ink
	chip.BackgroundTransparency = 0
	Widgets.corner(chip, UDim.new(0.5, 0))
	Widgets.padding(chip, 12, 12, 5, 5)
	chip.Parent = inner

	parts = { gui = gui, pop = pop, title = title, subtitle = subtitle, chip = chip }
	return gui
end

local function show(title: string, titleSize: number, subtitle: string, chip: string?, duration: number)
	local p = parts
	if not p then
		return
	end
	p.title.Text = title
	p.title.TextSize = titleSize
	p.title.TextColor3 = Theme.colors.gold
	p.subtitle.Text = subtitle
	p.subtitle.Visible = subtitle ~= ""
	p.chip.Text = chip or ""
	p.chip.Visible = chip ~= nil
	p.gui.Enabled = true
	bossStage = nil
	p.pop.Scale = 0.7
	TweenService:Create(p.pop, TweenInfo.new(LOOK.bannerPop, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	token += 1
	local mine = token
	task.delay(duration, function()
		if token == mine and parts then
			parts.gui.Enabled = false
			bossStage = nil
		end
	end)
end

function Banner.stageClear(stage: number, trophies: BigNum.BigNum, nextStage: number?)
	local reward = NumberFormat.short(trophies)
	local subtitle = if nextStage
		then string.format(TEXT.nextUnlocked, nextStage, reward)
		else string.format(TEXT.lastCleared, reward)
	show(string.format(TEXT.stageClear, stage), LOOK.clearTitleSize, subtitle, nil, LOOK.clearDuration)
end

function Banner.trophies(amount: BigNum.BigNum, stage: number, multiplier: number)
	show(
		string.format(TEXT.trophiesGain, NumberFormat.short(amount)),
		LOOK.trophiesTitleSize,
		TEXT.trophies,
		string.format(TEXT.source, stage, NumberFormat.short(BigNum.fromNumber(multiplier))),
		LOOK.trophiesDuration
	)
end

function Banner.bossDefeated(amount: BigNum.BigNum, stage: number, padReward: BigNum.BigNum)
	show(
		TEXT.bossDefeated,
		LOOK.clearTitleSize,
		string.format(TEXT.bossReward, NumberFormat.short(amount)),
		string.format(TEXT.bossPad, stage, NumberFormat.short(padReward)),
		LOOK.clearDuration
	)
	bossStage = stage
end

-- A Brainrot was bought (Phase 6): "Unlocked <name>!" and its base.
function Banner.brainrotUnlocked(name: string, base: BigNum.BigNum)
	show(
		string.format(Labels.brainrots.unlocked, name),
		LOOK.clearTitleSize,
		string.format(Labels.brainrots.perClick, NumberFormat.short(base)),
		nil,
		LOOK.clearDuration
	)
end

-- A title rolled that beats every title the player had (Phase 7).
function Banner.titleUnlocked(name: string, multiplier: number)
	show(
		string.format(Labels.titles.unlocked, name),
		LOOK.clearTitleSize,
		string.format(Labels.titles.power, NumberFormat.short(BigNum.fromNumber(multiplier))),
		nil,
		LOOK.clearDuration
	)
end

-- A trail was bought (Phase 7): it is worn at once.
function Banner.trailUnlocked(name: string, multiplier: number, titleLuck: number)
	show(
		string.format(Labels.trails.unlocked, name),
		LOOK.clearTitleSize,
		string.format(
			Labels.trails.bonus,
			NumberFormat.short(BigNum.fromNumber(multiplier)),
			NumberFormat.short(BigNum.fromNumber(titleLuck))
		),
		nil,
		LOOK.clearDuration
	)
end

function Banner.showsBoss(stage: number): boolean
	return bossStage == stage and parts ~= nil and parts.gui.Enabled
end

-- The texts on screen now (for tests).
function Banner.texts(): (string, string, string?)
	local p = parts
	assert(p, "Banner.texts before build")
	return p.title.Text, p.subtitle.Text, if p.chip.Visible then p.chip.Text else nil
end

function Banner.init()
	local gui = Banner.build()
	gui.Parent = (Players.LocalPlayer :: Player):FindFirstChildOfClass("PlayerGui")
end

return Banner

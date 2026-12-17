--!strict
--[[
	The active potions on the HUD (Phase 8, canvas board 25): under the
	counters at the top left, one dark pill per potion running, with its
	icon, "x2" and the time left; and a short notice when one is given
	("Luck Potion! x2 Luck +5:00"). It only draws; client/features/Boosting
	feeds it.

	  PotionHud.render(list)           list from PotionsView.active
	  PotionHud.notice(text)           the short notice, gone by itself; a
	                                   notice while one shows waits its
	                                   turn (a reward and its potions)
	  PotionHud.build(row?, toast?)    (tests: frames of their own) else the
	                                   HUD's regions
	  PotionHud.texts() -> { pills, notice }   (tests) what is drawn
	  PotionHud.setFriends(count)      the Friends pill (Phase 10): "x1.4
	                                   Friend Boost" after the potions; hidden at 0

	Looks in Theme.potions, texts in Labels.potions.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local TweenService = game:GetService("TweenService")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local NumberFormat = require(ReplicatedStorage.Shared.core.NumberFormat)
local PotionsView = require(script.Parent.Parent.state.PotionsView)
local Hud = require(script.Parent.Hud)
local HudLayout = require(script.Parent.HudLayout)
local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)

local LOOK = Theme.potions

local PotionHud = {}

type Pill = { frame: Frame, time: TextLabel, factor: TextLabel }

local row: Frame? = nil
local pills: { [string]: Pill } = {}
local toast: Frame? = nil
local toastText: TextLabel? = nil
local toastScale: UIScale? = nil
local toastToken = 0
local queue: { string } = {}
local showing = false
local MAX_QUEUED = 4

local function makePill(kind: string, order: number): Pill
	local color = (LOOK.colors :: { [string]: Color3 })[kind] or Theme.colors.white
	local frame = Instance.new("Frame")
	frame.Name = kind
	frame.LayoutOrder = order
	frame.BackgroundColor3 = Theme.colors.ink
	frame.BackgroundTransparency = Theme.panelTransparency
	frame.AutomaticSize = Enum.AutomaticSize.X
	frame.Size = UDim2.fromOffset(0, LOOK.height)
	frame.Visible = false
	Widgets.corner(frame, UDim.new(0.5, 0))
	local ring = Instance.new("UIStroke")
	ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ring.Color = color
	ring.Thickness = 3
	ring.Parent = frame
	Widgets.padding(frame, 5, 12)
	local layout = Widgets.list(frame, Enum.FillDirection.Horizontal, 8)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Left

	local disc = Instance.new("Frame")
	disc.Name = "Disc"
	disc.LayoutOrder = 1
	disc.Size = UDim2.fromOffset(LOOK.height - 10, LOOK.height - 10)
	disc.BackgroundColor3 = color
	Widgets.corner(disc, UDim.new(0.5, 0))
	Widgets.border(disc, 3)
	local icon = Widgets.icon({ emoji = (LOOK.icons :: { [string]: string })[kind] or "?" }, 20)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.Parent = disc
	disc.Parent = frame

	local factor = Widgets.text({ name = "Factor", text = "", size = 16, stroke = Theme.stroke.small })
	factor.LayoutOrder = 2
	factor.Parent = frame
	local time = Widgets.text({ name = "Time", text = "", size = 15, color = Theme.colors.paleGold })
	time.LayoutOrder = 3
	time.Parent = frame
	frame.Parent = row
	return { frame = frame, time = time, factor = factor }
end

-- After every potion, whatever runs.
local FRIENDS_ORDER = 1000

function PotionHud.setFriends(count: number)
	if not row then
		return
	end
	local pill = pills.friends
	if not pill then
		pill = makePill("friends", FRIENDS_ORDER)
		pills.friends = pill
	end
	pill.frame.Visible = count > 0
	pill.factor.Text = "x" .. NumberFormat.short(BigNum.fromNumber(Stats.friendsFactorOf(count)))
	pill.time.Text = Labels.friends.pill
end

function PotionHud.render(list: { PotionsView.Active })
	if not row then
		return
	end
	local shown: { [string]: boolean } = {}
	for order, entry in list do
		local pill = pills[entry.kind]
		if not pill then
			pill = makePill(entry.kind, order)
			pills[entry.kind] = pill
		end
		pill.frame.LayoutOrder = order
		pill.frame.Visible = true
		pill.factor.Text = "x" .. NumberFormat.short(BigNum.fromNumber(entry.factor))
		pill.time.Text = PotionsView.clock(entry.left)
		shown[entry.kind] = true
	end
	for kind, pill in pills do
		if not shown[kind] and kind ~= "friends" then
			pill.frame.Visible = false
		end
	end
end

local function showNext()
	local frame, label, scale = toast, toastText, toastScale
	local text = table.remove(queue, 1)
	if not frame or not label or not scale or text == nil then
		showing = false
		if frame then
			frame.Visible = false
		end
		return
	end
	showing = true
	label.Text = text
	frame.Visible = true
	scale.Scale = 0.7
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	toastToken += 1
	local mine = toastToken
	-- Shorter when more are waiting.
	local duration = if #queue > 0 then LOOK.toastDuration * 0.6 else LOOK.toastDuration
	task.delay(duration, function()
		if toastToken == mine then
			showNext()
		end
	end)
end

function PotionHud.notice(text: string)
	if #queue >= MAX_QUEUED then
		table.remove(queue, 1)
	end
	table.insert(queue, text)
	if not showing then
		showNext()
	end
end

function PotionHud.texts(): { pills: string, notice: string }
	local parts = {}
	if row then
		local frames: { Frame } = {}
		for _, pill in pills do
			if pill.frame.Visible then
				table.insert(frames, pill.frame)
			end
		end
		table.sort(frames, function(a: Frame, b: Frame): boolean
			return a.LayoutOrder < b.LayoutOrder
		end)
		for _, frame in frames do
			local factor = frame:FindFirstChild("Factor") :: TextLabel
			local time = frame:FindFirstChild("Time") :: TextLabel
			table.insert(parts, `{frame.Name} {factor.Text} {time.Text}`)
		end
	end
	return {
		pills = table.concat(parts, ","),
		notice = if toast and toast.Visible and toastText then toastText.Text else "",
	}
end

function PotionHud.build(rowFrame: Frame?, toastFrame: Frame?)
	table.clear(pills)
	table.clear(queue)
	showing = false
	local madeRow = rowFrame or Hud.region("Potions", Vector2.new(0, 0), UDim2.fromOffset(HudLayout.margin, HudLayout.potionsTop))
	local layout = Widgets.list(madeRow, Enum.FillDirection.Horizontal, LOOK.gap)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	row = madeRow

	local holder = toastFrame or Hud.region("PotionNotice", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, LOOK.toastTop))
	local frame = Instance.new("Frame")
	frame.Name = "Notice"
	frame.BackgroundColor3 = Theme.colors.cream
	frame.AutomaticSize = Enum.AutomaticSize.XY
	frame.Size = UDim2.new()
	frame.Visible = false
	Widgets.corner(frame, UDim.new(0, 18))
	Widgets.border(frame, 5)
	Widgets.padding(frame, 18, 18, 10, 10)
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	local label = Widgets.text({ name = "Text", text = "", size = 18, color = Theme.colors.ink })
	label.Parent = frame
	frame.Parent = holder
	toast, toastText, toastScale = frame, label, scale
end

function PotionHud.init()
	PotionHud.build()
end

return PotionHud

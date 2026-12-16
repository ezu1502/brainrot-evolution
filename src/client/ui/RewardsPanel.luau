--!strict
--[[
	The REWARDS panel (Phase 8, canvas board 23). It only draws a
	RewardsView screen and reports presses; client/features/Rewarding asks
	the server.

	Top: DAILY LOGIN, one card per day of the 7-day cycle (the ones claimed
	in this streak faded with a check, today's with CLAIM, the last one
	bigger). Below: PLAYTIME REWARDS, one row per timer (bar, time, reward,
	CLAIM when ready); a line says when the player is AFK.

	  RewardsPanel.render(screen) / open() / isOpen()
	  RewardsPanel.on(action, callback)   "claimLogin"(), "claimTimer"(id),
	                                      "restore"() (Restore Streak, Phase 9)
	  RewardsPanel.press(action, ...)     (tests) runs a press
	  RewardsPanel.texts() -> { [string]: string }   (tests) what is drawn

	Looks in Theme.rewards, texts in Labels.rewards.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Rewards = require(ReplicatedStorage.Shared.rules.Rewards)
local RewardsView = require(script.Parent.Parent.state.RewardsView)
local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)
local PanelHost = require(script.Parent.PanelHost)
local Store = require(script.Parent.Parent.platform.Store)

local LOOK = Theme.rewards
local TEXT = Labels.rewards
local INK = Theme.colors.ink

local RewardsPanel = {}

local listeners: { [string]: { (...any) -> () } } = {}
local window: Frame? = nil

type DayParts = { card: Frame, label: TextLabel, icon: TextLabel, reward: TextLabel, claim: TextButton, done: TextLabel }
type RowParts = { fill: Frame, time: TextLabel, reward: TextLabel, claim: TextButton }

local parts: any = {}
local dayParts: { DayParts } = {}
local rowParts: { [string]: RowParts } = {}

local function emit(action: string, ...: any)
	for _, callback in listeners[action] or {} do
		callback(...)
	end
end

function RewardsPanel.on(action: string, callback: (...any) -> ())
	listeners[action] = listeners[action] or {}
	table.insert(listeners[action], callback)
end

function RewardsPanel.press(action: string, ...: any)
	emit(action, ...)
end

local function label(name: string, value: string, size: number, color: Color3, order: number, parent: Instance, bold: boolean?): TextLabel
	local text = Widgets.text({ name = name, text = value, size = size, color = color, bold = bold })
	text.LayoutOrder = order
	text.Parent = parent
	return text
end

local function claimButton(name: string, width: number, action: () -> ()): TextButton
	local made = Widgets.button({
		name = name,
		size = Vector2.new(width, 36),
		color = LOOK.claim,
		text = TEXT.claim,
		textSize = 14,
		radius = 12,
		border = 4,
	})
	made.Activated:Connect(function()
		action()
	end)
	return made
end

-- A row with a heading on the left and a line of info on the right.
local function heading(name: string, title: string, order: number, parent: Instance, width: number): TextLabel
	local row = Instance.new("Frame")
	row.Name = name
	row.LayoutOrder = order
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromOffset(width, 26)
	local layout = Widgets.list(row, Enum.FillDirection.Horizontal, 12)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	label("Title", title, 20, INK, 1, row)
	local info = label("Info", "", 13, Theme.colors.muted, 2, row, true)
	local fill = Instance.new("UIFlexItem")
	fill.FlexMode = Enum.UIFlexMode.Fill
	fill.Parent = info
	info.TextXAlignment = Enum.TextXAlignment.Right
	row.Parent = parent
	return info
end

local function buildDay(day: number, parent: Instance): DayParts
	local width = if day == Rewards.default.loginDays() then LOOK.bigDayWidth else LOOK.daySize.X
	local card = Instance.new("Frame")
	card.Name = `Day{day}`
	card.LayoutOrder = day
	card.Size = UDim2.fromOffset(width, LOOK.daySize.Y)
	card.BackgroundColor3 = Theme.colors.white
	Widgets.corner(card, UDim.new(0, 16))
	Widgets.border(card, 4)
	Widgets.padding(card, 6, 6, 8, 8)
	local layout = Widgets.list(card, Enum.FillDirection.Vertical, 4)
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	local title = label("Day", string.format(TEXT.day, day), 14, INK, 1, card)
	local icon = label("Icon", "", 22, INK, 2, card)
	local reward = label("Reward", "", 11, Theme.colors.muted, 3, card, true)
	reward.AutomaticSize = Enum.AutomaticSize.Y
	reward.Size = UDim2.new(1, 0, 0, 0)
	reward.TextWrapped = true
	local claim = claimButton("Claim", math.min(92, width - 12), function()
		emit("claimLogin")
	end)
	claim.LayoutOrder = 4
	claim.Parent = card
	local done = label("Done", "✓", 18, Theme.colors.green, 5, card)
	card.Parent = parent
	return { card = card, label = title, icon = icon, reward = reward, claim = claim, done = done }
end

local function buildRow(timer: Rewards.Timer, order: number, parent: Instance, width: number): RowParts
	local row = Instance.new("Frame")
	row.Name = timer.id
	row.LayoutOrder = order
	row.Size = UDim2.fromOffset(width, LOOK.rowHeight)
	row.BackgroundColor3 = Theme.colors.white
	Widgets.corner(row, UDim.new(0, 16))
	Widgets.border(row, 4)
	Widgets.padding(row, 12, 12)
	local layout = Widgets.list(row, Enum.FillDirection.Horizontal, 14)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	local name = label("Name", (TEXT.timers :: { [string]: string })[timer.id] or timer.id, 16, INK, 1, row)
	name.AutomaticSize = Enum.AutomaticSize.Y
	name.Size = UDim2.fromOffset(130, 0)
	name.TextXAlignment = Enum.TextXAlignment.Left
	local color = (LOOK.bars :: { [string]: Color3 })[timer.id] or LOOK.claim
	local bar, fill = Widgets.progressBar("Bar", Vector2.new(100, 24), color)
	bar.LayoutOrder = 2
	local grow = Instance.new("UIFlexItem")
	grow.FlexMode = Enum.UIFlexMode.Fill
	grow.Parent = bar
	bar.Parent = row
	local time = label("Time", "", 14, INK, 3, row)
	time.AutomaticSize = Enum.AutomaticSize.Y
	time.Size = UDim2.fromOffset(110, 0)
	time.TextXAlignment = Enum.TextXAlignment.Right
	local chip = Instance.new("Frame")
	chip.Name = "Chip"
	chip.LayoutOrder = 4
	chip.BackgroundColor3 = INK
	chip.AutomaticSize = Enum.AutomaticSize.X
	chip.Size = UDim2.fromOffset(0, 24)
	Widgets.corner(chip, UDim.new(0, 10))
	Widgets.padding(chip, 9, 9)
	Widgets.list(chip, Enum.FillDirection.Horizontal, 0)
	local reward = label("Reward", "", 12, Theme.colors.paleGold, 1, chip)
	chip.Parent = row
	local claim = claimButton("Claim", 104, function()
		emit("claimTimer", timer.id)
	end)
	claim.LayoutOrder = 5
	claim.Parent = row
	row.Parent = parent
	return { fill = fill, time = time, reward = reward, claim = claim }
end

function RewardsPanel.render(screen: RewardsView.Screen)
	if not parts.loginInfo then
		return
	end
	parts.loginInfo.Text = string.format(TEXT.loginInfo, screen.day, #screen.days, RewardsView.clock(screen.nextIn))
	local restore = screen.restore
	parts.restoreRow.Visible = restore ~= nil
	if restore then
		parts.restoreText.Text = string.format(TEXT.restore, restore.day)
		parts.restoreChip.Text = if restore.credits > 0 then string.format(Labels.store.use, restore.credits) else Store.priceText("restoreStreak")
	end
	for index, entry in screen.days do
		local day = dayParts[index]
		if day then
			local faded = entry.state == "claimed"
			day.card.BackgroundColor3 = if entry.state == "today" or entry.state == "claimedToday" then LOOK.today else Theme.colors.white
			day.card.BackgroundTransparency = if faded then LOOK.claimedTransparency else 0
			day.icon.Text = if entry.icon then ((Theme.potions.icons :: { [string]: string })[entry.icon] or "?") else LOOK.trophyIcon
			day.reward.Text = entry.text
			day.claim.Visible = entry.state == "today"
			day.done.Visible = faded or entry.state == "claimedToday"
		end
	end
	parts.playtimeInfo.Text = if screen.afk then string.format(TEXT.afk, math.round(Rewards.default.afkSpeed() * 100)) else TEXT.playtimeInfo
	parts.playtimeInfo.TextColor3 = if screen.afk then Theme.colors.tomato else Theme.colors.muted
	for _, timer in screen.timers do
		local row = rowParts[timer.id]
		if row then
			row.fill.Size = UDim2.fromScale(math.clamp(timer.have / timer.every, 0, 1), 1)
			row.time.Text = timer.time
			row.time.TextColor3 = if timer.ready then LOOK.claim else INK
			row.reward.Text = timer.reward
			row.claim.BackgroundColor3 = if timer.ready then LOOK.claim else LOOK.claimOff
		end
	end
end

local function build(): Frame
	local panel, body, close = Widgets.panel({ name = "RewardsPanel", title = TEXT.title, color = LOOK.header, width = LOOK.width })
	close.Activated:Connect(function()
		PanelHost.close()
	end)
	local inner = LOOK.width - 56
	local loginInfo = heading("LoginHeading", TEXT.login, 1, body, inner)

	-- A lost streak can be brought back (Robux, Phase 9): shown only then.
	local restoreRow = Instance.new("Frame")
	restoreRow.Name = "Restore"
	restoreRow.LayoutOrder = 2
	restoreRow.BackgroundTransparency = 1
	restoreRow.Size = UDim2.fromOffset(inner, 44)
	restoreRow.Visible = false
	local restoreLayout = Widgets.list(restoreRow, Enum.FillDirection.Horizontal, 12)
	restoreLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	local restoreText = label("Text", "", 15, Theme.colors.tomato, 1, restoreRow)
	local restoreButton, restoreChip = Widgets.button({
		name = "RestoreButton",
		size = Vector2.new(210, 40),
		color = Theme.colors.magenta,
		text = TEXT.restoreButton,
		textSize = 14,
		radius = 12,
		border = 4,
		chip = { text = "", color = Theme.colors.paleGold },
	})
	restoreButton.LayoutOrder = 2
	restoreButton.Activated:Connect(function()
		emit("restore")
	end)
	restoreButton.Parent = restoreRow
	restoreRow.Parent = body

	local days = Instance.new("Frame")
	days.Name = "Days"
	days.LayoutOrder = 3
	days.BackgroundTransparency = 1
	days.Size = UDim2.fromOffset(inner, LOOK.daySize.Y)
	local daysLayout = Widgets.list(days, Enum.FillDirection.Horizontal, 10)
	daysLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	days.Parent = body
	table.clear(dayParts)
	for day = 1, Rewards.default.loginDays() do
		table.insert(dayParts, buildDay(day, days))
	end

	local playtimeInfo = heading("PlaytimeHeading", TEXT.playtime, 4, body, inner)
	local rows = Instance.new("Frame")
	rows.Name = "Timers"
	rows.LayoutOrder = 5
	rows.BackgroundTransparency = 1
	rows.Size = UDim2.fromOffset(inner, 0)
	rows.AutomaticSize = Enum.AutomaticSize.Y
	Widgets.list(rows, Enum.FillDirection.Vertical, 10)
	rows.Parent = body
	table.clear(rowParts)
	for order, timer in Rewards.default.timers() do
		rowParts[timer.id] = buildRow(timer, order, rows, inner)
	end
	label("Note", TEXT.note, 12, Theme.colors.muted, 6, body, true)

	parts = {
		loginInfo = loginInfo,
		playtimeInfo = playtimeInfo,
		restoreRow = restoreRow,
		restoreText = restoreText,
		restoreChip = restoreChip :: TextLabel,
	}
	panel.Visible = false
	return panel
end

function RewardsPanel.open()
	if window then
		PanelHost.open(window)
	end
end

function RewardsPanel.isOpen(): boolean
	return window ~= nil and PanelHost.isOpen(window :: Frame)
end

-- What is drawn, for tests.
function RewardsPanel.texts(): { [string]: string }
	local days = {}
	for _, day in dayParts do
		table.insert(days, `{day.reward.Text}{if day.claim.Visible then "=CLAIM" elseif day.done.Visible then "=done" else ""}`)
	end
	local timers = {}
	for _, timer in Rewards.default.timers() do
		local row = rowParts[timer.id]
		if row then
			table.insert(timers, `{timer.id} {row.time.Text}`)
		end
	end
	return {
		restore = if parts.restoreRow and parts.restoreRow.Visible then `{parts.restoreText.Text} {parts.restoreChip.Text}` else "",
		loginInfo = if parts.loginInfo then parts.loginInfo.Text else "",
		playtimeInfo = if parts.playtimeInfo then parts.playtimeInfo.Text else "",
		days = table.concat(days, ","),
		timers = table.concat(timers, ","),
	}
end

function RewardsPanel.build(): Frame
	window = build()
	return window :: Frame
end

function RewardsPanel.init()
	RewardsPanel.build()
end

return RewardsPanel

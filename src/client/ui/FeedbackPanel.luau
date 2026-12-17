--!strict
--[[
	The FEEDBACK window (Phase 10, canvas board 29). It only draws a
	FeedbackView screen and reports presses; client/features/Feedbacking
	sends.

	Before sending: the line asking for feedback, the text box with the
	count and the minimum, the reward (once a day) and SEND, on only when
	the text may be sent; a problem the server answered shows under the box.
	After sending (once today): the thanks, the reward got and a grey button
	with the time until the next one.

	  FeedbackPanel.render(screen) / open(onClosed?) / isOpen()
	  FeedbackPanel.on(action, callback)   "send"(text), "typed"()
	  FeedbackPanel.text() -> string / clear()
	  FeedbackPanel.press(action, ...) / type(text)   (tests)
	  FeedbackPanel.texts() -> { [string]: string }   (tests) what is drawn

	Looks in Theme.feedback, texts in Labels.feedback.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Feedback = require(ReplicatedStorage.Shared.rules.Feedback)
local FeedbackView = require(script.Parent.Parent.state.FeedbackView)
local Theme = require(script.Parent.Theme)
local Widgets = require(script.Parent.Widgets)
local PanelHost = require(script.Parent.PanelHost)

local LOOK = Theme.feedback
local TEXT = Labels.feedback
local INK = Theme.colors.ink

local FeedbackPanel = {}

local listeners: { [string]: { (...any) -> () } } = {}
local window: Frame? = nil
local parts: any = {}

local function emit(action: string, ...: any)
	for _, callback in listeners[action] or {} do
		callback(...)
	end
end

function FeedbackPanel.on(action: string, callback: (...any) -> ())
	listeners[action] = listeners[action] or {}
	table.insert(listeners[action], callback)
end

function FeedbackPanel.press(action: string, ...: any)
	emit(action, ...)
end

local function label(name: string, value: string, size: number, color: Color3, order: number, parent: Instance, bold: boolean?): TextLabel
	local text = Widgets.text({ name = name, text = value, size = size, color = color, bold = bold })
	text.LayoutOrder = order
	text.Parent = parent
	return text
end

function FeedbackPanel.text(): string
	local box = parts.box :: TextBox?
	return if box then box.Text else ""
end

function FeedbackPanel.clear()
	local box = parts.box :: TextBox?
	if box then
		box.Text = ""
	end
end

-- (tests) Types into the box as a player would.
function FeedbackPanel.type(text: string)
	local box = parts.box :: TextBox?
	if box then
		box.Text = text
	end
end

function FeedbackPanel.render(screen: FeedbackView.Screen)
	if not parts.form then
		return
	end
	parts.form.Visible = not screen.sent
	parts.done.Visible = screen.sent
	-- The grey wait button only after sending.
	parts.send.Visible = not screen.sent
	parts.waitButton.Visible = screen.sent
	parts.count.Text = screen.count
	parts.minimum.Text = screen.minimum
	parts.reward.Text = screen.reward
	parts.got.Text = screen.got
	parts.status.Visible = screen.status ~= nil
	parts.status.Text = screen.status or ""
	parts.send.BackgroundColor3 = if screen.canSend then LOOK.send else LOOK.sendOff
	parts.send.Active = screen.canSend
	parts.sendText.Text = if screen.sending then TEXT.sending else TEXT.send
	parts.wait.Text = screen.again
end

local function build(): Frame
	local panel, body, close = Widgets.panel({ name = "FeedbackPanel", title = TEXT.title, color = LOOK.header, width = LOOK.width })
	close.Activated:Connect(function()
		PanelHost.close()
	end)
	local inner = LOOK.width - 56
	local intro = label("Intro", TEXT.intro, 16, INK, 1, body)
	intro.TextWrapped = true
	intro.AutomaticSize = Enum.AutomaticSize.Y
	intro.Size = UDim2.fromOffset(inner, 0)
	intro.TextXAlignment = Enum.TextXAlignment.Left

	-- Before sending.
	local form = Widgets.group("Form")
	form.LayoutOrder = 2
	local formLayout = Widgets.list(form, Enum.FillDirection.Vertical, 8)
	formLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	form.Parent = body
	label("Label", TEXT.label, 15, INK, 1, form)
	local box = Instance.new("TextBox")
	box.Name = "Box"
	box.LayoutOrder = 2
	box.Size = UDim2.fromOffset(inner, LOOK.boxHeight)
	box.BackgroundColor3 = Theme.colors.white
	box.ClearTextOnFocus = false
	box.MultiLine = true
	box.TextWrapped = true
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.TextYAlignment = Enum.TextYAlignment.Top
	box.Font = Theme.fontBold
	box.TextSize = 15
	box.TextColor3 = INK
	box.PlaceholderText = TEXT.intro
	box.Text = ""
	Widgets.corner(box, UDim.new(0, 16))
	Widgets.border(box, 4)
	Widgets.padding(box, 12, 12, 10, 10)
	box:GetPropertyChangedSignal("Text"):Connect(function()
		-- Never longer than the most the server takes.
		local limit = Feedback.default.maxLength() * 2
		if #box.Text > limit then
			box.Text = string.sub(box.Text, 1, limit)
		end
		emit("typed")
	end)
	box.Parent = form
	local counts = Instance.new("Frame")
	counts.Name = "Counts"
	counts.LayoutOrder = 3
	counts.BackgroundTransparency = 1
	counts.Size = UDim2.fromOffset(inner, 18)
	local minimum = Widgets.text({ name = "Minimum", text = "", size = 12, color = Theme.colors.muted, bold = true })
	minimum.Parent = counts
	local count = Widgets.text({ name = "Count", text = "", size = 12, color = Theme.colors.muted, bold = true })
	count.AnchorPoint = Vector2.new(1, 0)
	count.Position = UDim2.fromScale(1, 0)
	count.Parent = counts
	counts.Parent = form
	local status = label("Status", "", 14, LOOK.problem, 4, form, true)
	status.Visible = false

	-- After sending (once today).
	local done = Widgets.group("Done")
	done.LayoutOrder = 3
	local doneLayout = Widgets.list(done, Enum.FillDirection.Vertical, 8)
	doneLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	done.Visible = false
	done.Parent = body
	label("Check", "✓", 44, Theme.colors.green, 1, done)
	label("Thanks", TEXT.thanks, 22, INK, 2, done)
	local got = label("Got", "", 14, Theme.colors.muted, 3, done, true)

	local band = Instance.new("Frame")
	band.Name = "Reward"
	band.LayoutOrder = 4
	band.Size = UDim2.fromOffset(inner, 40)
	band.BackgroundColor3 = LOOK.band
	Widgets.corner(band, UDim.new(0, 14))
	Widgets.padding(band, 12, 12)
	local bandLayout = Widgets.list(band, Enum.FillDirection.Horizontal, 10)
	bandLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	local icon = Widgets.icon({ emoji = (Theme.potions.icons :: { [string]: string }).luck or "?" }, 24)
	icon.LayoutOrder = 1
	icon.Parent = band
	local reward = label("Text", "", 14, INK, 2, band, true)
	band.Parent = body

	local buttons = Widgets.group("Buttons")
	buttons.LayoutOrder = 5
	Widgets.list(buttons, Enum.FillDirection.Horizontal, 0)
	buttons.Parent = body
	local send, _, sendText = Widgets.button({
		name = "Send",
		size = Vector2.new(220, 52),
		color = LOOK.sendOff,
		text = TEXT.send,
		textSize = 22,
		radius = 14,
		border = 4,
	})
	send.Activated:Connect(function()
		if send.Active then
			emit("send", box.Text)
		end
	end)
	send.Parent = buttons
	local wait, _, waitText = Widgets.button({
		name = "Wait",
		size = Vector2.new(300, 52),
		color = LOOK.sendOff,
		text = "",
		textSize = 16,
		radius = 14,
		border = 4,
	})
	wait.Active = false
	wait.AutoButtonColor = false
	wait.Parent = buttons

	parts = {
		form = form,
		done = done,
		box = box,
		count = count,
		minimum = minimum,
		status = status,
		reward = reward,
		got = got,
		send = send,
		sendText = sendText,
		waitButton = wait,
		wait = waitText,
	}
	wait.Visible = false
	panel.Visible = false
	return panel
end

function FeedbackPanel.open(onClosed: (() -> ())?)
	if window then
		PanelHost.open(window, onClosed)
	end
end

function FeedbackPanel.isOpen(): boolean
	return window ~= nil and PanelHost.isOpen(window :: Frame)
end

-- What is drawn, for tests.
function FeedbackPanel.texts(): { [string]: string }
	if not parts.form then
		return {}
	end
	return {
		state = if parts.done.Visible then "sent" else "form",
		count = parts.count.Text,
		status = if parts.status.Visible then parts.status.Text else "",
		reward = parts.reward.Text,
		send = if parts.send.Visible then `{parts.sendText.Text}={if parts.send.Active then "on" else "off"}` else "",
		wait = if parts.waitButton.Visible then parts.wait.Text else "",
	}
end

function FeedbackPanel.build(): Frame
	window = build()
	return window :: Frame
end

function FeedbackPanel.init()
	FeedbackPanel.build()
end

return FeedbackPanel

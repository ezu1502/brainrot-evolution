--!strict
--[[
	The ranking boards on the map (Phase 10, canvas board 28): one on each
	TV of the Leaderboards wall (tag "Leaderboard", attribute Index = the
	board's place in Balance.rankings; drawn on its Anchors.Screen part).
	Each shows the top the server sends ("Rankings"), in a list that
	scrolls, with the top 3 in gold, silver and bronze, the player's own row
	highlighted, and a strip with the player's place and value. A first
	version: polish comes later.

	Drawn on this screen only (a SurfaceGui in PlayerGui, so the list can be
	scrolled); the server decides every score.

	  RankingBoards.texts(index) -> { [string]: string }?   (tests)
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Rankings = require(ReplicatedStorage.Shared.rules.Rankings)
local Net = require(script.Parent.Parent.platform.Net)
local ShownState = require(script.Parent.Parent.state.ShownState)
local RankingView = require(script.Parent.Parent.state.RankingView)
local Theme = require(script.Parent.Parent.ui.Theme)
local Widgets = require(script.Parent.Parent.ui.Widgets)

local LOOK = Theme.ranking
local INK = Theme.colors.ink
local REDRAW_EVERY = 1
local TAG = "Leaderboard"

local RankingBoards = {}

type RowParts = { frame: Frame, rank: TextLabel, avatar: ImageLabel, name: TextLabel, value: TextLabel, userId: number? }
type BoardParts = {
	id: string,
	gui: SurfaceGui,
	list: ScrollingFrame,
	rows: { RowParts },
	empty: TextLabel,
	youRank: TextLabel,
	youValue: TextLabel,
}

local boards: { [Instance]: BoardParts } = {}
local waiting: { [Instance]: RBXScriptConnection } = {}
local tops: { [string]: { any } } = {}

-- Head shots, by user id (asked once each).
local avatars: { [number]: string } = {}
local asked: { [number]: boolean } = {}

local function avatarOf(userId: number, image: ImageLabel)
	local known = avatars[userId]
	if known then
		image.Image = known
		return
	end
	image.Image = ""
	if asked[userId] then
		return
	end
	asked[userId] = true
	task.spawn(function()
		local ok, content = pcall(Players.GetUserThumbnailAsync, Players, userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
		if ok and type(content) == "string" then
			avatars[userId] = content
		end
	end)
end

local function text(name: string, value: string, size: number, color: Color3, parent: Instance, bold: boolean?): TextLabel
	local label = Widgets.text({ name = name, text = value, size = size, color = color, bold = bold })
	label.Parent = parent
	return label
end

local function makeRow(parent: Instance, order: number, width: number): RowParts
	local frame = Instance.new("Frame")
	frame.Name = `Row{order}`
	frame.LayoutOrder = order
	frame.Size = UDim2.fromOffset(width, LOOK.rowHeight)
	frame.BackgroundColor3 = Theme.colors.white
	Widgets.corner(frame, UDim.new(0, 10))
	local stroke = Instance.new("UIStroke")
	stroke.Name = "Line"
	stroke.Thickness = 3
	stroke.Color = LOOK.rowLine
	stroke.Parent = frame
	Widgets.padding(frame, 10, 12)
	local layout = Widgets.list(frame, Enum.FillDirection.Horizontal, 10)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	local rank = text("Rank", "", 16, INK, frame)
	rank.AutomaticSize = Enum.AutomaticSize.None
	rank.Size = UDim2.fromOffset(40, 28)
	rank.BackgroundTransparency = 1
	Widgets.corner(rank, UDim.new(0, 8))
	rank.LayoutOrder = 1
	local avatar = Instance.new("ImageLabel")
	avatar.Name = "Avatar"
	avatar.LayoutOrder = 2
	avatar.Size = UDim2.fromOffset(30, 30)
	avatar.BackgroundColor3 = Theme.colors.disabled
	Widgets.corner(avatar, UDim.new(0.5, 0))
	avatar.Parent = frame
	local name = text("Name", "", 16, INK, frame, true)
	name.LayoutOrder = 3
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.TextTruncate = Enum.TextTruncate.AtEnd
	name.AutomaticSize = Enum.AutomaticSize.None
	name.Size = UDim2.fromOffset(0, 28)
	local fill = Instance.new("UIFlexItem")
	fill.FlexMode = Enum.UIFlexMode.Fill
	fill.Parent = name
	local value = text("Value", "", 17, INK, frame)
	value.LayoutOrder = 4
	frame.Parent = parent
	return { frame = frame, rank = rank, avatar = avatar, name = name, value = value }
end

local function build(id: string, screen: BasePart): BoardParts
	local width = math.floor(screen.Size.X * LOOK.pixelsPerStud)
	local gui = Instance.new("SurfaceGui")
	gui.Name = `RankingBoard_{id}`
	gui.Adornee = screen
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = LOOK.pixelsPerStud
	gui.LightInfluence = 0
	gui.MaxDistance = LOOK.maxDistance
	gui.ResetOnSpawn = false

	local back = Instance.new("Frame")
	back.Name = "Board"
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Theme.colors.cream
	back.BorderSizePixel = 0
	back.Parent = gui
	local column = Widgets.list(back, Enum.FillDirection.Vertical, 0)
	column.VerticalAlignment = Enum.VerticalAlignment.Top
	column.HorizontalAlignment = Enum.HorizontalAlignment.Center

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.LayoutOrder = 1
	header.Size = UDim2.new(1, 0, 0, LOOK.headerHeight)
	header.BackgroundColor3 = (LOOK.headers :: { [string]: Color3 })[id] or Theme.colors.gold
	header.BorderSizePixel = 0
	header.Parent = back
	local title = Widgets.text({ name = "Title", text = (Labels.ranking.titles :: { [string]: string })[id] or id, size = 34, stroke = Theme.stroke.large })
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.fromScale(0.5, 0.5)
	title.Parent = header

	local list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.LayoutOrder = 2
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.ScrollBarThickness = 10
	list.ScrollBarImageColor3 = INK
	Widgets.padding(list, 12, 12, 8, 8)
	Widgets.list(list, Enum.FillDirection.Vertical, LOOK.rowGap)
	local grow = Instance.new("UIFlexItem")
	grow.FlexMode = Enum.UIFlexMode.Fill
	grow.Parent = list
	list.Size = UDim2.new(1, 0, 0, 0)
	list.Parent = back
	local empty = text("Empty", Labels.ranking.empty, 18, Theme.colors.muted, list, true)

	local you = Instance.new("Frame")
	you.Name = "You"
	you.LayoutOrder = 3
	you.Size = UDim2.new(1, -24, 0, LOOK.youHeight)
	you.BackgroundColor3 = INK
	Widgets.corner(you, UDim.new(0, 12))
	Widgets.padding(you, 14, 14)
	local youLayout = Widgets.list(you, Enum.FillDirection.Horizontal, 12)
	youLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	local youLabel = text("Label", Labels.ranking.you, 17, Theme.colors.paleGold, you)
	youLabel.LayoutOrder = 1
	local youRank = text("Rank", "", 18, Theme.colors.white, you)
	youRank.LayoutOrder = 2
	local spacer = Instance.new("Frame")
	spacer.Name = "Spacer"
	spacer.LayoutOrder = 3
	spacer.BackgroundTransparency = 1
	spacer.Size = UDim2.fromOffset(0, 1)
	local spread = Instance.new("UIFlexItem")
	spread.FlexMode = Enum.UIFlexMode.Fill
	spread.Parent = spacer
	spacer.Parent = you
	local youValue = text("Value", "", 18, Theme.colors.white, you)
	youValue.LayoutOrder = 4
	you.Parent = back

	local footer = text(
		"Footer",
		string.format(Labels.ranking.footer, Rankings.default.top(), math.max(1, math.round(Rankings.default.readEvery() / 60))),
		13,
		Theme.colors.muted,
		back,
		true
	)
	footer.LayoutOrder = 4
	footer.AutomaticSize = Enum.AutomaticSize.X
	footer.Size = UDim2.fromOffset(0, 26)

	local player = Players.LocalPlayer
	local playerGui = player and player:FindFirstChildOfClass("PlayerGui")
	gui.Parent = playerGui or nil
	local parts: BoardParts = { id = id, gui = gui, list = list, rows = {}, empty = empty, youRank = youRank, youValue = youValue }
	parts.list:SetAttribute("RowWidth", width - 24 - 14)
	return parts
end

local function render(parts: BoardParts)
	local shown = ShownState.current()
	local player = Players.LocalPlayer
	local view = RankingView.board(parts.id, tops[parts.id], if player then player.UserId else 0, shown and shown.data)
	local width = parts.list:GetAttribute("RowWidth") :: number
	for index, row in view.rows do
		local row_ = parts.rows[index]
		if row_ == nil then
			row_ = makeRow(parts.list, index, width)
			parts.rows[index] = row_
		end
		row_.frame.Visible = true
		local medal = LOOK.medals[row.rank]
		row_.rank.Text = string.format(Labels.ranking.place, row.rank)
		row_.rank.BackgroundTransparency = if medal then 0 else 1
		row_.rank.BackgroundColor3 = medal or Theme.colors.white
		row_.frame.BackgroundColor3 = if row.me then LOOK.mine else (LOOK.medalRows[row.rank] or Theme.colors.white)
		local line = row_.frame:FindFirstChild("Line")
		if line and line:IsA("UIStroke") then
			line.Color = medal or LOOK.rowLine
		end
		row_.name.Text = row.name
		row_.value.Text = row.value
		if row_.userId ~= row.userId or row_.avatar.Image == "" then
			row_.userId = row.userId
			avatarOf(row.userId, row_.avatar)
		end
	end
	for index = #view.rows + 1, #parts.rows do
		parts.rows[index].frame.Visible = false
	end
	parts.empty.Visible = #view.rows == 0
	parts.youRank.Text = view.youRank
	parts.youValue.Text = view.youValue
end

local function track(model: Instance)
	if boards[model] then
		return
	end
	local index = model:GetAttribute("Index")
	local board = if type(index) == "number" then Rankings.default.boards()[index] else nil
	if board == nil then
		return
	end
	local anchors = model:FindFirstChild("Anchors")
	local screen = anchors and anchors:FindFirstChild("Screen")
	if not (screen and screen:IsA("BasePart")) then
		-- Streaming: the board can arrive before its parts.
		if not waiting[model] then
			waiting[model] = model.DescendantAdded:Connect(function()
				track(model)
			end)
		end
		return
	end
	if waiting[model] then
		waiting[model]:Disconnect()
		waiting[model] = nil
	end
	local parts = build(board.id, screen)
	boards[model] = parts
	render(parts)
end

local function untrack(model: Instance)
	local parts = boards[model]
	if parts then
		parts.gui:Destroy()
		boards[model] = nil
	end
	if waiting[model] then
		waiting[model]:Disconnect()
		waiting[model] = nil
	end
end

local function renderAll()
	for _, parts in boards do
		render(parts)
	end
end

-- What a board draws, for tests: by its Index.
function RankingBoards.texts(index: number): { [string]: string }?
	for model, parts in boards do
		if model:GetAttribute("Index") == index then
			local rows = {}
			for _, row in parts.rows do
				if row.frame.Visible then
					table.insert(rows, `{row.rank.Text} {row.name.Text} {row.value.Text}`)
				end
			end
			return { id = parts.id, rows = table.concat(rows, ","), you = `{parts.youRank.Text} {parts.youValue.Text}` }
		end
	end
	return nil
end

-- (tests) Takes a "Rankings" message as the server sends it.
function RankingBoards.receive(payload: any)
	if type(payload) ~= "table" or type(payload.boards) ~= "table" then
		return
	end
	for _, board in payload.boards do
		if type(board) == "table" and type(board.id) == "string" and type(board.entries) == "table" then
			tops[board.id] = board.entries
		end
	end
	renderAll()
end

function RankingBoards.init()
	Net.on("Rankings", RankingBoards.receive)
end

function RankingBoards.start()
	for _, model in CollectionService:GetTagged(TAG) do
		track(model)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(track)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(untrack)
	task.spawn(function()
		while true do
			task.wait(REDRAW_EVERY)
			renderAll()
		end
	end)
end

-- (tests) Draws a board on a part of the test's own.
function RankingBoards.trackForTest(model: Instance)
	track(model)
end

function RankingBoards.untrackForTest(model: Instance)
	untrack(model)
end

return RankingBoards

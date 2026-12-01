--!strict
--[[
	Full-screen block shown whenever progress cannot change. This is only the
	explanation: the real lock is on the server.

	PLACEHOLDER visuals and texts. The visual identity and the game's
	language are not decided yet.
]]

local Players = game:GetService("Players")

local Net = require(script.Parent.Parent.platform.Net)
local Replica = require(script.Parent.Parent.platform.Replica)

local TEXT = {
	loadingTitle = "Carregando seus dados...",
	loadingBody = "Aguarde um momento.",
	failedTitle = "Não foi possível carregar seus dados",
	failedBody = "Houve um problema ao carregar seu progresso. Nada será alterado até o carregamento funcionar. Tente novamente.",
	lockedBody = "Seu progresso ainda está aberto em outro servidor. Aguarde e tente novamente. Isso pode levar alguns minutos.",
	newerBody = "Seu progresso foi salvo por uma versão mais nova do jogo. Saia e entre novamente.",
	lostBody = "A conexão com seu progresso foi interrompida. As últimas alterações podem não ter sido salvas. Tente novamente.",
	pausedTitle = "Problema ao salvar",
	pausedBody = "Seu progresso está pausado para ser protegido. Continuaremos tentando salvar. Se você sair agora, as últimas alterações podem ser perdidas.",
	leaveHint = "Se o problema continuar, saia e entre novamente.",
	retry = "Tentar novamente",
	retryIn = "Tentar novamente (%d s)",
}

local DataGate = {}

local screen: ScreenGui
local title: TextLabel
local body: TextLabel
local retryButton: TextButton
local current: Replica.State

local function label(parent: Instance, order: number, size: number, height: number): TextLabel
	local result = Instance.new("TextLabel")
	result.LayoutOrder = order
	result.Size = UDim2.new(1, 0, 0, height)
	result.BackgroundTransparency = 1
	result.Font = Enum.Font.GothamMedium
	result.TextColor3 = Color3.new(1, 1, 1)
	result.TextSize = size
	result.TextWrapped = true
	result.Parent = parent
	return result
end

local function build(): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "DataGate"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 1000

	-- A button so that it swallows input; Modal frees a locked mouse.
	local blocker = Instance.new("TextButton")
	blocker.Name = "Blocker"
	blocker.Size = UDim2.fromScale(1, 1)
	blocker.BackgroundColor3 = Color3.fromRGB(15, 10, 35)
	blocker.BackgroundTransparency = 0.15
	blocker.BorderSizePixel = 0
	blocker.AutoButtonColor = false
	blocker.Modal = true
	blocker.Text = ""
	blocker.Parent = gui

	local column = Instance.new("Frame")
	column.AnchorPoint = Vector2.new(0.5, 0.5)
	column.Position = UDim2.fromScale(0.5, 0.5)
	column.Size = UDim2.new(0.8, 0, 0, 260)
	column.BackgroundTransparency = 1
	column.Parent = blocker

	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(520, 260)
	limit.Parent = column

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 12)
	layout.Parent = column

	title = label(column, 1, 24, 60)
	title.Name = "Title"
	body = label(column, 2, 17, 110)
	body.Name = "Body"

	retryButton = Instance.new("TextButton")
	retryButton.Name = "Retry"
	retryButton.LayoutOrder = 3
	retryButton.Size = UDim2.fromOffset(280, 52)
	retryButton.BackgroundColor3 = Color3.fromRGB(0, 160, 255)
	retryButton.Font = Enum.Font.GothamBold
	retryButton.TextColor3 = Color3.new(1, 1, 1)
	retryButton.TextSize = 18
	retryButton.Parent = column
	Instance.new("UICorner").Parent = retryButton

	return gui
end

local function secondsLeft(): number
	return math.max(0, math.ceil((current.retryAt or 0) - os.clock()))
end

local function renderButton()
	local seconds = secondsLeft()
	local usable = seconds == 0
	retryButton.Active = usable
	retryButton.AutoButtonColor = usable
	retryButton.BackgroundTransparency = if usable then 0 else 0.6
	retryButton.Text = if usable then TEXT.retry else string.format(TEXT.retryIn, seconds)
end

local function render(state: Replica.State)
	current = state
	screen.Enabled = state.status ~= "ready"
	retryButton.Visible = false

	if state.status == "loading" then
		title.Text = TEXT.loadingTitle
		body.Text = TEXT.loadingBody
	elseif state.status == "paused" then
		title.Text = TEXT.pausedTitle
		body.Text = TEXT.pausedBody
	elseif state.status == "failed" then
		title.Text = TEXT.failedTitle
		local message = TEXT.failedBody
		if state.reason == "locked" then
			message = TEXT.lockedBody
		elseif state.reason == "newer" then
			message = TEXT.newerBody
		elseif state.reason == "lost" then
			message = TEXT.lostBody
		end
		-- This server can never read a newer save, so there is no retry.
		if state.reason ~= "newer" then
			message ..= "\n" .. TEXT.leaveHint
			retryButton.Visible = true
			renderButton()
		end
		body.Text = message
	end
end

function DataGate.init()
	screen = build()
	retryButton.Activated:Connect(function()
		if current.status == "failed" and secondsLeft() == 0 then
			Net.send("RetryLoad")
		end
	end)
	screen.Parent = (Players.LocalPlayer :: Player):FindFirstChildOfClass("PlayerGui")
	Replica.subscribe(render)
end

function DataGate.start()
	task.spawn(function()
		while true do
			task.wait(0.25)
			if retryButton.Visible then
				renderButton()
			end
		end
	end)
end

return table.freeze(DataGate)

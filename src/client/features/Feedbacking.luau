--!strict
--[[
	The FEEDBACK totem on the client (Phase 10). The server decides; this
	only asks and shows:
	  * Roblox's E button on the totem (tag "FeedbackTotem", at its
	    Anchors.Prompt part; made here, on this screen only) opens the
	    FEEDBACK window (board 29);
	  * SEND asks SendFeedback with the text; the answer (FeedbackResult)
	    shows under the box, or the window turns to the thanks once sent
	    (the potion shows its own notice).
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Net = require(script.Parent.Parent.platform.Net)
local ShownState = require(script.Parent.Parent.state.ShownState)
local FeedbackView = require(script.Parent.Parent.state.FeedbackView)
local FeedbackPanel = require(script.Parent.Parent.ui.FeedbackPanel)
local Theme = require(script.Parent.Parent.ui.Theme)

local TAG = "FeedbackTotem"
local REDRAW_EVERY = 1

local Feedbacking = {}

-- The last answer of the server ("sending" while waiting for it).
local answer: string? = nil

local function refresh()
	if not FeedbackPanel.isOpen() then
		return
	end
	local shown = ShownState.current()
	FeedbackPanel.render(FeedbackView.screen(shown and shown.data, os.time(), FeedbackPanel.text(), answer))
end

local function open()
	local shown = ShownState.current()
	if shown and shown.data then
		answer = nil
		FeedbackPanel.open()
		refresh()
	end
end

local waiting: { [Instance]: RBXScriptConnection } = {}

local function track(model: Instance)
	local anchors = model:FindFirstChild("Anchors")
	local part = anchors and anchors:FindFirstChild("Prompt")
	if not (part and part:IsA("BasePart")) then
		-- Streaming: the totem can arrive before its parts.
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
	if part:FindFirstChild("FeedbackPrompt") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "FeedbackPrompt"
	prompt.ActionText = Labels.feedback.prompt
	prompt.ObjectText = Labels.feedback.object
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = Theme.feedback.promptDistance
	prompt.RequiresLineOfSight = false
	prompt.Triggered:Connect(open)
	prompt.Parent = part
end

function Feedbacking.init()
	FeedbackPanel.on("typed", function()
		if answer ~= "sending" and answer ~= "ok" then
			answer = nil -- a new text: the old problem no longer applies
		end
		refresh()
	end)
	FeedbackPanel.on("send", function(text: string)
		answer = "sending"
		refresh()
		Net.send("SendFeedback", text)
	end)
	Net.on("FeedbackResult", function(payload: any)
		local status = if type(payload) == "table" and type(payload.status) == "string" then payload.status else "error"
		answer = status
		if status == "ok" then
			FeedbackPanel.clear()
		end
		refresh()
	end)
	ShownState.subscribe(function()
		refresh()
	end)
end

function Feedbacking.start()
	for _, model in CollectionService:GetTagged(TAG) do
		track(model)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(track)
	task.spawn(function()
		while true do
			task.wait(REDRAW_EVERY)
			refresh()
		end
	end)
end

return table.freeze(Feedbacking)

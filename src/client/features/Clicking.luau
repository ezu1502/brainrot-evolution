--!strict
--[[
	The click loop on the client: input -> limit -> send -> predict -> show.

	A click is sent and predicted only while the data is "ready". Loading,
	paused or failed: nothing is sent and nothing is shown (the DataGate screen
	explains why), and pending predictions are dropped. The server decides
	what every click is worth; the client only shows it early, with the same
	rule (Stats.clickGain).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local Net = require(script.Parent.Parent.platform.Net)
local Replica = require(script.Parent.Parent.platform.Replica)
local ClickInput = require(script.Parent.Parent.input.ClickInput)
local ClickLimiter = require(script.Parent.Parent.input.ClickLimiter)
local ClickPrediction = require(script.Parent.Parent.state.ClickPrediction)
local PowerHud = require(script.Parent.Parent.ui.PowerHud)

-- A predicted click not confirmed in this time was dropped by the server.
local PREDICTION_TTL = 1.5

local Clicking = {}

local prediction = ClickPrediction.new(os.clock, PREDICTION_TTL)
local limiter = ClickLimiter.new(os.clock)
local current: Replica.State? = nil

local function render()
	PowerHud.set(prediction.shown())
end

local function onState(state: Replica.State)
	current = state
	if state.data then
		prediction.serverUpdate(Stats.powerOf(state.data))
	end
	if state.status ~= "ready" then
		prediction.reset()
	end
	render()
end

local function onClick(_position: Vector2)
	local state = current
	if not state or state.status ~= "ready" or not state.data then
		return
	end
	if not limiter.allow() then
		return
	end
	Net.send("Click")
	prediction.predict(Stats.clickGain(state.data))
	render()
end

function Clicking.init()
	Replica.subscribe(onState)
end

function Clicking.start()
	ClickInput.connect(onClick)
end

return table.freeze(Clicking)

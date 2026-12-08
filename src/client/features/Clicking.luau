--!strict
--[[
	The click loop on the client: input -> limit -> send -> predict -> show,
	with the feedback (floating gain, punch, sparks, sound) and a discreet
	mark on the bar when the shown Level goes up.

	A click is sent and predicted only while the data is "ready". Loading,
	paused or failed: nothing is sent and nothing is shown (the DataGate screen
	explains why), and pending predictions are dropped. The server decides
	what every click is worth; the client only shows it early, with the same
	rule (Stats.clickGain).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local Progression = require(ReplicatedStorage.Shared.rules.Progression)
local Net = require(script.Parent.Parent.platform.Net)
local Replica = require(script.Parent.Parent.platform.Replica)
local ClickInput = require(script.Parent.Parent.input.ClickInput)
local ClickLimiter = require(script.Parent.Parent.input.ClickLimiter)
local ClickPrediction = require(script.Parent.Parent.state.ClickPrediction)
local LevelTracker = require(script.Parent.Parent.state.LevelTracker)
local ShownState = require(script.Parent.Parent.state.ShownState)
local ClickFeedback = require(script.Parent.Parent.ui.ClickFeedback)
local PowerHud = require(script.Parent.Parent.ui.PowerHud)

-- A predicted click not confirmed in this time was dropped by the server.
local PREDICTION_TTL = 1.5

local Clicking = {}

local prediction = ClickPrediction.new(os.clock, PREDICTION_TTL)
local limiter = ClickLimiter.new(os.clock)
local levels = LevelTracker.new()
local current: Replica.State? = nil
-- The Training Pad the server says the player is on (nil: none).
local activePad: number? = nil

local function render()
	local shown = prediction.shown()
	PowerHud.set(shown)
	local state = current
	-- Everything else that shows stats (Rebirth badge, panels) reads this.
	ShownState.publish({
		power = shown,
		data = if state then state.data else nil,
		status = if state then state.status else nil,
		pad = activePad,
	})
	if not shown then
		levels.reset()
		return
	end
	local level = Progression.default.levelOf(shown)
	if levels.observe(level) then
		PowerHud.levelUp()
	end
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

local function onClick(position: Vector2)
	local state = current
	if not state or state.status ~= "ready" or not state.data then
		return
	end
	if not limiter.allow() then
		return
	end
	Net.send("Click")
	local gain = Stats.clickGain(state.data, activePad)
	prediction.predict(gain)
	ClickFeedback.gain(position, gain)
	PowerHud.punch()
	render()
end

-- An auto click the server is making right now (AutoClicking keeps the
-- same pace): shown early and looking like a hand click, at a random spot.
-- Nothing is sent: the server runs the auto-clicker itself.
function Clicking.autoClick()
	local state = current
	if not state or state.status ~= "ready" or not state.data then
		return
	end
	local gain = Stats.clickGain(state.data, activePad)
	prediction.predict(gain)
	ClickFeedback.autoClick(gain)
	PowerHud.punch()
	render()
end

-- A passive click of the pad the player is on (the server credits it): the
-- number rises early and the "+N/s" beside it hops, with no screen effects.
function Clicking.passiveClick()
	local state = current
	if not state or state.status ~= "ready" or not state.data then
		return
	end
	prediction.predict(Stats.clickGain(state.data, activePad))
	PowerHud.pulseRate()
	render()
end

function Clicking.init()
	Net.on("PadState", function(padState: any)
		activePad = if type(padState) == "table" and type(padState.pad) == "number" then padState.pad else nil
		render()
	end)
	Replica.subscribe(onState)
end

function Clicking.start()
	ClickInput.connect(onClick)
end

return table.freeze(Clicking)

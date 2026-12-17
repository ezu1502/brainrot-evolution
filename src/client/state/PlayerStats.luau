--!strict
--[[
	The local player's numbers: the server's data and status (Replica), the
	Training Pad the server says they are on, and the predicted Power of gains
	not yet confirmed. Publishes ShownState on every change; everything on
	screen reads from there.

	  PlayerStats.init()               wires Replica and PadState
	  PlayerStats.ready() -> boolean   the data may change right now
	  PlayerStats.predict(count) -> gain?
	      `count` clicks' worth happening now (a click: 1, a bubble: its
	      multiplier): shown early; nil unless "ready"

	  PlayerStats.new(clock, publish)  the same without the wiring (tests):
	      onState(state), setPad(pad), ready(), predict(count)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local Net = require(script.Parent.Parent.platform.Net)
local Replica = require(script.Parent.Parent.platform.Replica)
local ClickPrediction = require(script.Parent.ClickPrediction)
local ShownState = require(script.Parent.ShownState)
local FriendsHere = require(script.Parent.FriendsHere)

-- A predicted gain not confirmed in this time was dropped by the server.
local PREDICTION_TTL = 1.5

local PlayerStats = {}

function PlayerStats.new(clock: () -> number, publish: (shown: ShownState.Shown) -> ())
	local prediction = ClickPrediction.new(clock, PREDICTION_TTL)
	local current: Replica.State? = nil
	local pad: number? = nil
	-- The fraction kept between predicted gains (the Power stays whole):
	-- the server's, then carried along by each prediction.
	local carry = 0

	local function render()
		local state = current
		publish({
			power = prediction.shown(),
			data = if state then state.data else nil,
			status = if state then state.status else nil,
			pad = pad,
		})
	end

	local stats = {}

	function stats.onState(state: Replica.State)
		current = state
		if state.data then
			prediction.serverUpdate(Stats.powerOf(state.data))
			carry = Stats.powerCarryOf(state.data)
		end
		if state.status ~= "ready" then
			prediction.reset()
		end
		render()
	end

	function stats.setPad(index: number?)
		pad = index
		render()
	end

	function stats.ready(): boolean
		local state = current
		return state ~= nil and state.status == "ready" and state.data ~= nil
	end

	function stats.predict(count: number): BigNum.BigNum?
		local state = current
		if not state or state.status ~= "ready" or not state.data then
			return nil
		end
		local gain, left = Stats.clicksGain(state.data, count, pad, carry, FriendsHere.count())
		carry = left
		prediction.predict(gain)
		render()
		return gain
	end

	return table.freeze(stats)
end

local default = PlayerStats.new(os.clock, ShownState.publish)

PlayerStats.ready = default.ready
PlayerStats.predict = default.predict

function PlayerStats.init()
	Net.on("PadState", function(padState: any)
		default.setPad(if type(padState) == "table" and type(padState.pad) == "number" then padState.pad else nil)
	end)
	Replica.subscribe(default.onState)
end

return table.freeze(PlayerStats)

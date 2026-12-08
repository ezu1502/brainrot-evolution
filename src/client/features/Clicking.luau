--!strict
--[[
	The click on the client: input -> limit -> send -> predict -> feedback
	(floating gain, sparks, punch, sound).

	A click is sent and predicted only while the data is "ready". Loading,
	paused or failed: nothing is sent (the DataGate screen explains why). The
	server decides what every click is worth; the client only shows it early
	(state/PlayerStats), with the same rule.
]]

local Net = require(script.Parent.Parent.platform.Net)
local ClickInput = require(script.Parent.Parent.input.ClickInput)
local ClickLimiter = require(script.Parent.Parent.input.ClickLimiter)
local PlayerStats = require(script.Parent.Parent.state.PlayerStats)
local ClickFeedback = require(script.Parent.Parent.ui.ClickFeedback)
local PowerHud = require(script.Parent.Parent.ui.PowerHud)

local Clicking = {}

local limiter = ClickLimiter.new(os.clock)

local function onClick(position: Vector2)
	if not PlayerStats.ready() or not limiter.allow() then
		return
	end
	Net.send("Click")
	local gain = PlayerStats.predict(1)
	if gain then
		ClickFeedback.gain(position, gain)
		PowerHud.punch()
	end
end

-- An auto click the server is making right now (AutoClicking keeps the
-- same pace): shown early and looking like a hand click, at a random spot.
-- Nothing is sent: the server runs the auto-clicker itself.
function Clicking.autoClick()
	local gain = PlayerStats.predict(1)
	if gain then
		ClickFeedback.autoClick(gain)
		PowerHud.punch()
	end
end

-- A passive click of the pad the player is on (the server credits it): the
-- number rises early and the "+N/s" beside it hops, with no screen effects.
function Clicking.passiveClick()
	if PlayerStats.predict(1) then
		PowerHud.pulseRate()
	end
end

function Clicking.start()
	ClickInput.connect(onClick)
end

return table.freeze(Clicking)

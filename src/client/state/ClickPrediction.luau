--!strict
--[[
	Shows a click's gain at once, before the server confirms it, and settles
	with the server without counting anything twice.

	  shown = last Power from the server
	        + gains of clicks not yet confirmed - the part already received

	When a newer server Power arrives, its increase confirms the oldest pending
	clicks (each pending click is removed once the increase covers its gain).
	An increase smaller than a pending gain (a big bubble confirmed in pieces)
	is kept as `credit` and taken off what is shown, so nothing shows twice.
	A server Power that went DOWN (a reset or a purchase) clears every pending
	click: the server is the truth. A pending click never confirmed within
	`ttl` seconds (the server dropped it) is forgotten; the client mirrors the
	server's limit, so that is rare.

	Pure logic with an injected clock, so it is tested without Roblox.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)

type BigNum = BigNum.BigNum
type Pending = { at: number, gain: BigNum }

local ClickPrediction = {}

function ClickPrediction.new(clock: () -> number, ttl: number)
	assert(type(ttl) == "number" and ttl > 0, "ClickPrediction: ttl must be > 0")

	local server: BigNum? = nil
	local pending: { Pending } = {}
	-- Server increase not yet matched to a whole pending click.
	local credit = BigNum.ZERO

	local function dropExpired()
		local now = clock()
		while pending[1] and now - pending[1].at > ttl do
			table.remove(pending, 1)
		end
		if not pending[1] then
			credit = BigNum.ZERO
		end
	end

	local prediction = {}

	-- A new Power from the server.
	function prediction.serverUpdate(power: BigNum)
		local previous = server
		server = power
		if previous == nil then
			return
		end
		if BigNum.lt(power, previous) then
			table.clear(pending)
			credit = BigNum.ZERO
			return
		end
		credit = BigNum.add(credit, BigNum.sub(power, previous))
		while pending[1] and BigNum.gte(credit, pending[1].gain) do
			credit = BigNum.sub(credit, pending[1].gain)
			table.remove(pending, 1)
		end
		if not pending[1] then
			credit = BigNum.ZERO
		end
	end

	-- A click the client sent, worth `gain`. Ignored until a server Power exists.
	function prediction.predict(gain: BigNum)
		if server ~= nil then
			table.insert(pending, { at = clock(), gain = gain })
		end
	end

	-- Forget every pending click (the data stopped being "ready").
	function prediction.reset()
		table.clear(pending)
		credit = BigNum.ZERO
	end

	-- The Power to show, or nil before the first server Power.
	function prediction.shown(): BigNum?
		if server == nil then
			return nil
		end
		dropExpired()
		local waiting = BigNum.ZERO
		for _, click in pending do
			waiting = BigNum.add(waiting, click.gain)
		end
		return BigNum.add(server, BigNum.subOrZero(waiting, credit))
	end

	function prediction.pendingCount(): number
		dropExpired()
		return #pending
	end

	return table.freeze(prediction)
end

return table.freeze(ClickPrediction)

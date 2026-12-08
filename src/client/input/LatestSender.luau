--!strict
--[[
	Sends a choice to the server without ever going over its rate limit, which
	would drop the message silently and leave the screen showing something the
	server is not doing.

	At most one message per `interval` seconds. A value chosen in between is
	held, and only the latest one goes when the interval ends. The server's
	limit stays the authority.

	  LatestSender.new(interval, send, clock, delay)
	    sender.push(value)  sends it now, or as soon as the interval allows
	    sender.holding()    a newer value than the last sent is still waiting

	clock() and delay(seconds, callback) are given, so tests drive the time.
]]

local LatestSender = {}

function LatestSender.new(
	interval: number,
	send: (value: string) -> (),
	clock: () -> number,
	delay: (seconds: number, callback: () -> ()) -> ()
)
	assert(interval > 0 and interval < math.huge, "LatestSender: interval must be a finite number > 0")

	local nextAt = -math.huge
	local held: string? = nil
	local scheduled = false

	local function dispatch(value: string)
		nextAt = clock() + interval
		send(value)
	end

	local function flush()
		scheduled = false
		local value = held
		if value then
			held = nil
			dispatch(value)
		end
	end

	local sender = {}

	function sender.push(value: string)
		if not scheduled and clock() >= nextAt then
			dispatch(value)
			return
		end
		held = value
		if not scheduled then
			scheduled = true
			delay(nextAt - clock(), flush)
		end
	end

	function sender.holding(): boolean
		return held ~= nil
	end

	return table.freeze(sender)
end

return table.freeze(LatestSender)

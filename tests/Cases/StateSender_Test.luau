-- Timing rules of ServerScriptService.Server.platform.PlayerData.StateSender,
-- with a fake clock and a fake scheduler (callbacks run when time reaches them).
return function(t)
	local StateSender = require(game:GetService("ServerScriptService").Server.platform.PlayerData.StateSender)
	local expect = t.expect

	local INTERVAL = 0.125 -- exact in binary, so time arithmetic has no noise

	local function setup()
		local env = { time = 0, queue = {}, views = {}, sent = {} }
		env.sender = StateSender.new({
			clock = function()
				return env.time
			end,
			delay = function(seconds, callback)
				table.insert(env.queue, { at = env.time + seconds, callback = callback })
			end,
			interval = INTERVAL,
			viewOf = function(player)
				return env.views[player]
			end,
			send = function(player, view)
				-- A remote delivers a copy of the view as it is right now.
				table.insert(env.sent, { player = player, at = env.time, status = view.status, value = view.value })
			end,
		})
		-- Moves time forward, running every callback that comes due, in order.
		function env.advance(seconds)
			local target = env.time + seconds
			while true do
				table.sort(env.queue, function(a, b)
					return a.at < b.at
				end)
				local nextItem = env.queue[1]
				if not nextItem or nextItem.at > target then
					break
				end
				table.remove(env.queue, 1)
				env.time = math.max(env.time, nextItem.at)
				nextItem.callback()
			end
			env.time = target
		end
		function env.set(player, status, value)
			env.views[player] = { status = status, value = value }
			env.sender.changed(player)
		end
		return env
	end

	local A, B = { Name = "A" }, { Name = "B" }

	t.test("the first state of a player goes out at once", function()
		local env = setup()
		env.set(A, "loading", nil)
		expect.equal(#env.sent, 1)
		expect.equal(env.sent[1].status, "loading")
		expect.equal(#env.queue, 0)
	end)

	t.test("a data change after the interval goes out at once", function()
		local env = setup()
		env.set(A, "ready", 1)
		env.advance(INTERVAL)
		env.set(A, "ready", 2)
		expect.equal(#env.sent, 2)
		expect.equal(env.sent[2].value, 2)
		expect.equal(#env.queue, 0)
	end)

	t.test("data changes inside the interval are grouped into one send with the newest data", function()
		local env = setup()
		env.set(A, "ready", 0)
		for value = 1, 30 do
			env.set(A, "ready", value)
		end
		expect.equal(#env.sent, 1) -- only the first
		expect.equal(#env.queue, 1) -- one grouped send, however many changes
		env.advance(INTERVAL)
		expect.equal(#env.sent, 2)
		expect.equal(env.sent[2].value, 30)
		expect.equal(env.sent[2].at, INTERVAL) -- exactly at the end of the interval
	end)

	t.test("under constant changes, data sends keep the minimum spacing and the last one arrives", function()
		local env = setup()
		env.set(A, "ready", 0)
		-- A change every 1/64 s for 2 seconds (faster than the interval).
		local value = 0
		for _ = 1, 128 do
			env.advance(1 / 64)
			value += 1
			env.set(A, "ready", value)
		end
		env.advance(1) -- let the last grouped send go out
		for index = 2, #env.sent do
			local gap = env.sent[index].at - env.sent[index - 1].at
			if gap < INTERVAL then
				error(string.format("sends %d and %d only %.4f s apart", index - 1, index, gap))
			end
		end
		expect.equal(env.sent[#env.sent].value, value)
		expect.equal(#env.queue, 0)
	end)

	t.test("a status change goes out at once, even inside the interval", function()
		local env = setup()
		env.set(A, "ready", 1)
		env.set(A, "ready", 2) -- grouped
		env.set(A, "paused", 2) -- status: at once
		expect.equal(#env.sent, 2)
		expect.equal(env.sent[2].status, "paused")
		-- The grouped send it replaced sends nothing more.
		env.advance(INTERVAL)
		expect.equal(#env.sent, 2)
	end)

	t.test("a change of reason alone also goes out at once", function()
		local env = setup()
		env.views[A] = { status = "failed", reason = "locked" }
		env.sender.changed(A)
		env.views[A] = { status = "failed", reason = "unavailable" }
		env.sender.changed(A)
		expect.equal(#env.sent, 2)
	end)

	t.test("an old state never follows a newer status", function()
		local env = setup()
		env.set(A, "ready", 1)
		env.set(A, "ready", 2) -- grouped send scheduled while ready
		env.set(A, "paused", 3) -- the status moves on before it runs
		env.advance(1)
		local statuses = {}
		for _, message in env.sent do
			table.insert(statuses, message.status)
		end
		expect.equal(table.concat(statuses, ","), "ready,paused")
		expect.equal(env.sent[#env.sent].value, 3)
	end)

	t.test("an explicit request goes out at once and replaces a grouped send", function()
		local env = setup()
		env.set(A, "ready", 1)
		env.set(A, "ready", 2) -- grouped
		env.sender.sync(A)
		expect.equal(#env.sent, 2)
		expect.equal(env.sent[2].value, 2)
		env.advance(INTERVAL)
		expect.equal(#env.sent, 2)
	end)

	t.test("nothing is scheduled while nothing changes", function()
		local env = setup()
		env.set(A, "ready", 1)
		env.advance(10)
		expect.equal(#env.sent, 1)
		expect.equal(#env.queue, 0)
	end)

	t.test("a player who left gets nothing from a callback scheduled before", function()
		local env = setup()
		env.set(A, "ready", 1)
		env.set(A, "ready", 2) -- grouped
		env.sender.forget(A)
		env.advance(1)
		expect.equal(#env.sent, 1)
	end)

	t.test("a player who joins again is not reached by the old visit's callback", function()
		local env = setup()
		local firstVisit = { Name = "Same", UserId = 7 }
		env.set(firstVisit, "ready", 1)
		env.set(firstVisit, "ready", 2) -- grouped, for the first visit
		env.sender.forget(firstVisit)
		env.views[firstVisit] = nil

		-- Same account, new Player object, inside the old interval.
		local secondVisit = { Name = "Same", UserId = 7 }
		env.set(secondVisit, "loading", nil)
		expect.equal(#env.sent, 2)
		expect.equal(env.sent[2].player, secondVisit)
		env.advance(1)
		expect.equal(#env.sent, 2) -- the old callback sent nothing to anyone
	end)

	t.test("nothing is sent while there is no view (the player is leaving)", function()
		local env = setup()
		env.set(A, "ready", 1)
		env.set(A, "ready", 2) -- grouped
		env.views[A] = nil
		env.advance(1)
		env.sender.changed(A)
		env.sender.sync(A)
		expect.equal(#env.sent, 1)
	end)

	t.test("players are paced independently", function()
		local env = setup()
		env.set(A, "ready", 1)
		env.set(A, "ready", 2) -- grouped for A
		env.set(B, "ready", 1) -- B's first: at once
		expect.equal(#env.sent, 2)
		expect.equal(env.sent[2].player, B)
		env.advance(INTERVAL)
		expect.equal(#env.sent, 3)
		expect.equal(env.sent[3].player, A)
	end)

	t.test("refuses an invalid interval", function()
		for _, interval in { 0, -1, 0 / 0, math.huge, "0.1" } do
			expect.throws(function()
				StateSender.new({
					clock = os.clock,
					delay = function() end,
					interval = interval :: any,
					viewOf = function() end,
					send = function() end,
				})
			end)
		end
	end)
end

-- Tests for the paced sender behind the auto-click buttons (pure logic, fake
-- clock and scheduler). Times are exact in binary (multiples of 1/8 s).
return function(t)
	local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
	local LatestSender = require(client.input.LatestSender)
	local InboundGate = require(game:GetService("ServerScriptService").Server.platform.InboundGate)
	local Contract = require(game:GetService("ReplicatedStorage").Shared.net.Contract)
	local expect = t.expect

	local function setup(interval, onSend)
		local env = { time = 0, sent = {}, waiting = {} }
		env.sender = LatestSender.new(interval, function(value)
			table.insert(env.sent, value)
			if onSend then
				onSend(value, env.time)
			end
		end, function()
			return env.time
		end, function(seconds, callback)
			table.insert(env.waiting, { at = env.time + seconds, callback = callback })
		end)
		-- Moves the clock to `time`, running what falls due on the way.
		function env.advance(time)
			while env.waiting[1] and env.waiting[1].at <= time do
				local due = table.remove(env.waiting, 1)
				env.time = due.at
				due.callback()
			end
			env.time = time
		end
		return env
	end

	t.test("sends the first value at once", function()
		local env = setup(0.5)
		env.sender.push("free")
		expect.equal(table.concat(env.sent, ","), "free")
		expect.falsy(env.sender.holding())
	end)

	t.test("holds what comes too soon and sends only the latest", function()
		local env = setup(0.5)
		env.sender.push("free")
		env.advance(0.125)
		env.sender.push("off")
		env.advance(0.25)
		env.sender.push("op")
		expect.truthy(env.sender.holding())
		expect.equal(table.concat(env.sent, ","), "free")
		env.advance(0.5)
		expect.equal(table.concat(env.sent, ","), "free,op")
		expect.falsy(env.sender.holding())
	end)

	t.test("sends at once again after a quiet interval", function()
		local env = setup(0.5)
		env.sender.push("free")
		env.advance(0.5)
		env.sender.push("off")
		expect.equal(table.concat(env.sent, ","), "free,off")
		expect.equal(#env.waiting, 0)
	end)

	t.test("mashing the buttons never goes over the server's limit", function()
		local definition = Contract.toServer.SetAutoClick
		local time = 0
		local gate = InboundGate.new(definition, function()
			return time
		end)
		local refused, serverMode = 0, "off"
		local env = setup(1 / definition.perSecond, function(value, at)
			time = at
			if gate.allow("player", value) then
				serverMode = value
			else
				refused += 1
			end
		end)
		local last = "off"
		for press = 1, 81 do -- 8 presses a second for 10 seconds
			env.advance(press / 8)
			last = if press % 2 == 1 then "free" else "off"
			env.sender.push(last)
		end
		env.advance(20)
		expect.equal(refused, 0)
		expect.equal(serverMode, last)
		expect.falsy(env.sender.holding())
	end)

	t.test("rejects an interval that is not a positive number", function()
		for _, bad in { 0, -1, math.huge, 0 / 0 } do
			expect.throws(function()
				setup(bad)
			end)
		end
	end)
end

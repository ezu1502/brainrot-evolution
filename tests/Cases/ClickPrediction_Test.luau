-- Tests for the client's click prediction and click limiter (pure logic,
-- fake clock). They live in StarterPlayerScripts.Client.
return function(t)
	local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
	local ClickPrediction = require(client.state.ClickPrediction)
	local ClickLimiter = require(client.input.ClickLimiter)
	local LevelTracker = require(client.state.LevelTracker)
	local shared = game:GetService("ReplicatedStorage").Shared
	local BigNum = require(shared.core.BigNum)
	local Contract = require(shared.net.Contract)
	local expect = t.expect

	local N = BigNum.fromNumber
	local ONE = N(1)

	local function setup(ttl)
		local env = { time = 0 }
		env.prediction = ClickPrediction.new(function()
			return env.time
		end, ttl or 1.5)
		return env
	end

	local function expectShown(env, expected)
		local shown = env.prediction.shown()
		if expected == nil then
			expect.equal(shown, nil)
			return
		end
		if not (shown and BigNum.eq(shown, N(expected))) then
			error(`expected {expected}, got {shown and BigNum.serialize(shown) or "nil"}`, 2)
		end
	end

	t.test("shows nothing, and predicts nothing, before the server's Power", function()
		local env = setup()
		env.prediction.predict(ONE)
		expectShown(env, nil)
		env.prediction.serverUpdate(N(10))
		expectShown(env, 10)
		expect.equal(env.prediction.pendingCount(), 0)
	end)

	t.test("a click shows its gain at once", function()
		local env = setup()
		env.prediction.serverUpdate(N(10))
		for _ = 1, 3 do
			env.prediction.predict(ONE)
		end
		expectShown(env, 13)
	end)

	t.test("the server's increase confirms clicks instead of adding them again", function()
		local env = setup()
		env.prediction.serverUpdate(N(10))
		for _ = 1, 3 do
			env.prediction.predict(ONE)
		end
		env.prediction.serverUpdate(N(12)) -- two of the three arrived
		expectShown(env, 13)
		expect.equal(env.prediction.pendingCount(), 1)
		env.prediction.serverUpdate(N(13)) -- the last one
		expectShown(env, 13)
		expect.equal(env.prediction.pendingCount(), 0)
	end)

	t.test("an increase from elsewhere confirms what it covers and shows the server", function()
		local env = setup()
		env.prediction.serverUpdate(N(10))
		env.prediction.predict(ONE)
		env.prediction.serverUpdate(N(500))
		expectShown(env, 500)
		expect.equal(env.prediction.pendingCount(), 0)
	end)

	t.test("a big gain confirmed in pieces never shows twice", function()
		local env = setup()
		env.prediction.serverUpdate(N(1000))
		env.prediction.predict(N(12)) -- a passive click
		env.prediction.predict(N(120)) -- a bubble
		expectShown(env, 1132)
		env.prediction.serverUpdate(N(1120)) -- the bubble arrives first
		expectShown(env, 1132) -- not 1240
		env.prediction.serverUpdate(N(1132)) -- then the passive click
		expectShown(env, 1132)
		expect.equal(env.prediction.pendingCount(), 0)
		-- A later click is not confirmed by what already arrived.
		env.prediction.predict(N(12))
		expectShown(env, 1144)
	end)

	t.test("a lower server Power (reset or purchase) wins and clears the predictions", function()
		local env = setup()
		env.prediction.serverUpdate(N(1000))
		env.prediction.predict(ONE)
		env.prediction.predict(ONE)
		env.prediction.serverUpdate(N(0))
		expectShown(env, 0)
		expect.equal(env.prediction.pendingCount(), 0)
	end)

	t.test("a click the server never confirms is forgotten after the ttl", function()
		local env = setup(1.5)
		env.prediction.serverUpdate(N(10))
		env.prediction.predict(ONE)
		env.time = 1.5
		expectShown(env, 11)
		env.time = 1.51
		expectShown(env, 10)
	end)

	t.test("reset drops every prediction", function()
		local env = setup()
		env.prediction.serverUpdate(N(10))
		env.prediction.predict(ONE)
		env.prediction.reset()
		expectShown(env, 10)
	end)

	t.test("never counts a click twice and ends on the server's value", function()
		-- Clicks are confirmed by the server in batches, out of step with the
		-- clicks, as the grouped state sends do.
		local random = Random.new(1205)
		local env = setup(100)
		local server = 0
		env.prediction.serverUpdate(N(server))
		local sent, confirmed = 0, 0
		for _ = 1, 500 do
			if random:NextNumber() < 0.6 then
				env.prediction.predict(ONE)
				sent += 1
			end
			if random:NextNumber() < 0.3 and confirmed < sent then
				confirmed = random:NextInteger(confirmed + 1, sent)
				server = confirmed
				env.prediction.serverUpdate(N(server))
			end
			local shown = BigNum.toNumber(env.prediction.shown())
			-- Never below the server, never above every click sent.
			expect.truthy(shown >= server and shown <= sent)
		end
		env.prediction.serverUpdate(N(sent))
		expectShown(env, sent)
		expect.equal(env.prediction.pendingCount(), 0)
	end)

	t.test("refuses an invalid ttl", function()
		for _, ttl in { 0, -1, "1" } do
			expect.throws(function()
				ClickPrediction.new(os.clock, ttl :: any)
			end)
		end
	end)

	t.test("the client limiter mirrors the server's Click limit", function()
		local env = { time = 0 }
		local limiter = ClickLimiter.new(function()
			return env.time
		end)
		local definition = Contract.toServer.Click
		local allowed = 0
		for _ = 1, 40 do
			if limiter.allow() then
				allowed += 1
			end
		end
		expect.equal(allowed, definition.burst)
		env.time = 0.5
		allowed = 0
		for _ = 1, 40 do
			if limiter.allow() then
				allowed += 1
			end
		end
		expect.equal(allowed, 0.5 * definition.perSecond)
	end)

	t.test("a Level going up is celebrated once; joining and resets are not", function()
		local tracker = LevelTracker.new()
		expect.falsy(tracker.observe(3)) -- the first Level seen (joining)
		expect.falsy(tracker.observe(3)) -- same Level
		expect.truthy(tracker.observe(4)) -- up: celebrate
		expect.falsy(tracker.observe(4))
		expect.truthy(tracker.observe(7)) -- several at once: one celebration
		expect.falsy(tracker.observe(0)) -- down (a reset): no celebration
		expect.truthy(tracker.observe(1))
		tracker.reset()
		expect.falsy(tracker.observe(5)) -- after a reset the next Level is a fresh start
	end)
end

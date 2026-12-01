-- Behaviour while saves are failing, with the real configured timings.
-- One or two "servers" share a store; time is fake.
return function(t)
	local PlayerData = game:GetService("ServerScriptService").Server.platform.PlayerData
	local Config = require(PlayerData.Config)
	local PlayerSessions = require(PlayerData.PlayerSessions)
	local SessionStore = require(PlayerData.SessionStore)
	local Schema = require(PlayerData.Schema)
	local FakeStore = require(game:GetService("ServerStorage").UnitTest.Support.FakeStore)
	local expect = t.expect

	local USER, KEY = 1, "player_1"

	local function newWorld()
		return { time = 1000, fake = FakeStore() }
	end

	local function newServer(world, name)
		local server = {
			down = false, -- only this server cannot reach the store
			attempts = {}, -- time of every request it made
			pauses = 0, -- times progress was paused
			announced = {}, -- statuses sent through onChanged
		}
		local ids = 0
		local sessions
		sessions = PlayerSessions.new({
			store = SessionStore.new({
				update = function(key, transform)
					table.insert(server.attempts, world.time)
					if server.down then
						error("this server is offline")
					end
					world.fake.update(key, transform)
				end,
				now = function()
					return world.time
				end,
				schema = Schema,
				lockTimeout = Config.lockTimeout,
			}),
			validate = Schema.validate,
			config = Config.sessions,
			clock = function()
				return world.time
			end,
			sleep = function(seconds)
				world.time += seconds
				task.wait()
			end,
			spawn = function(callback)
				task.spawn(callback)
			end,
			random = function()
				return 0
			end,
			newSessionId = function()
				ids += 1
				return name .. ids
			end,
			keyFor = function(userId)
				return "player_" .. userId
			end,
			onChanged = function(userId)
				local view = sessions.view(userId)
				table.insert(server.announced, view and view.status)
			end,
			onLoaded = function() end,
			log = function(message)
				if string.find(message, "progress paused", 1, true) then
					server.pauses += 1
				end
			end,
		})
		server.sessions = sessions
		return server
	end

	local function status(server)
		local view = server.sessions.view(USER)
		return view and view.status
	end

	local function expectStatus(server, expected)
		local actual = status(server)
		if actual ~= expected then
			error(`expected {expected}, got {actual}`, 2)
		end
	end

	local function mark(server, value)
		return server.sessions.update(USER, function(draft)
			draft.marker = value
		end)
	end

	local function marker(world)
		return world.fake.records[KEY].data.marker
	end

	-- Advances time as the service loop does.
	local function run(world, server, seconds, each)
		for _ = 1, seconds // Config.tickSeconds do
			world.time += Config.tickSeconds
			server.sessions.tick()
			task.wait()
			if each then
				each()
			end
		end
	end

	local function openAndPause(world, server)
		server.sessions.open(USER)
		mark(server, "before outage")
		server.down = true
		run(world, server, Config.sessions.leaseTimeout)
		expectStatus(server, "paused")
	end

	t.test("keeps retrying through a long outage and never unblocks", function()
		local world = newWorld()
		local a = newServer(world, "a")
		openAndPause(world, a)
		local firstPausedAttempt = #a.attempts + 1

		run(world, a, 3600, function()
			expectStatus(a, "paused")
			expect.falsy(mark(a, "blocked"))
			expect.equal(a.sessions.get(USER), nil)
		end)

		local count = #a.attempts - firstPausedAttempt + 1
		expect.truthy(count >= 3600 // 20)
		for index = firstPausedAttempt + 1, #a.attempts do
			local gap = a.attempts[index] - a.attempts[index - 1]
			if gap < Config.sessions.pausedSaveInterval or gap > Config.sessions.pausedSaveInterval + Config.tickSeconds then
				error(`gap of {gap} s between paused attempts`)
			end
		end
		expect.equal(a.sessions.view(USER).data.marker, "before outage")
	end)

	t.test("pauses no later than the lease after the last confirmed save", function()
		local world = newWorld()
		local a = newServer(world, "a")
		a.sessions.open(USER)
		run(world, a, 600)
		a.down = true
		local lastConfirmed = world.fake.records[KEY].session.updatedAt
		run(world, a, 600, function()
			if world.time - lastConfirmed >= Config.sessions.leaseTimeout then
				expectStatus(a, "paused")
			end
		end)
	end)

	t.test("a write reported as failed does not unblock, even if applied", function()
		local world = newWorld()
		local a = newServer(world, "a")
		openAndPause(world, a)
		a.down = false
		world.fake.failNext(3, "ambiguous")
		world.time += Config.sessions.pausedSaveInterval
		for _ = 1, 3 do
			a.sessions.save(USER)
			expect.equal(marker(world), "before outage")
			expectStatus(a, "paused")
		end
		a.sessions.save(USER)
		expectStatus(a, "ready")
	end)

	t.test("does not unblock while changes made before the pause are unsaved", function()
		local world = newWorld()
		local a = newServer(world, "a")
		a.sessions.open(USER)
		mark(a, "older")
		world.time += 230
		world.fake.gate = true
		task.spawn(a.sessions.save, USER)
		mark(a, "newer")
		world.time += 10 -- the lease expires while the save is in flight
		expectStatus(a, "paused")

		world.fake.gate = false
		for _ = 1, 5 do
			task.wait()
		end
		expect.equal(marker(world), "older")
		expectStatus(a, "paused")
		expect.falsy(mark(a, "must stay blocked"))

		run(world, a, Config.sessions.pausedSaveInterval)
		expect.equal(marker(world), "newer")
		expectStatus(a, "ready")
	end)

	t.test("a confirmation older than the lease never unblocks", function()
		local world = newWorld()
		local a = newServer(world, "a")
		openAndPause(world, a)
		a.down = false
		world.fake.gate = true
		task.spawn(a.sessions.save, USER)
		world.time += Config.sessions.leaseTimeout
		world.fake.gate = false
		for _ = 1, 5 do
			task.wait()
		end
		expectStatus(a, "paused")
		-- It must not have passed through "ready" and been paused again.
		expect.equal(a.pauses, 1)

		world.time += Config.sessions.pausedSaveInterval
		a.sessions.save(USER)
		expectStatus(a, "ready")
	end)

	t.test("a load slower than the lease starts paused, never ready", function()
		local world = newWorld()
		local a = newServer(world, "a")
		world.fake.gate = true
		task.spawn(a.sessions.open, USER)
		world.time += Config.sessions.leaseTimeout
		world.fake.gate = false
		for _ = 1, 5 do
			task.wait()
		end
		expectStatus(a, "paused")
		expect.falsy(table.find(a.announced, "ready"))
	end)

	t.test("two servers are never ready for the same player at once", function()
		local world = newWorld()
		local a = newServer(world, "a")
		local b = newServer(world, "b")
		a.sessions.open(USER)
		mark(a, "from a")
		a.sessions.save(USER)
		local lockedAt = world.fake.records[KEY].session.updatedAt
		a.down = true

		local opened = false
		local bReadyAt
		run(world, a, 900, function()
			if not opened then
				opened = true
				b.sessions.open(USER)
			elseif status(b) == "failed" then
				b.sessions.retry(USER)
			end
			b.sessions.tick()
			task.wait()
			if status(b) == "ready" then
				bReadyAt = bReadyAt or world.time
				expect.truthy(status(a) ~= "ready")
			end
		end)

		expect.truthy(bReadyAt ~= nil)
		expect.truthy(bReadyAt - lockedAt >= Config.lockTimeout)
		expect.equal(b.sessions.get(USER).marker, "from a")

		-- The old server comes back: it must not write or unblock.
		mark(b, "from b")
		b.sessions.save(USER)
		a.down = false
		table.clear(a.announced)
		run(world, a, 60)
		expectStatus(a, "failed")
		expect.equal(a.sessions.view(USER).reason, "lost")
		expect.falsy(table.find(a.announced, "ready"))
		expect.equal(marker(world), "from b")
	end)

	t.test("leaving while paused still saves the latest data", function()
		local world = newWorld()
		local a = newServer(world, "a")
		openAndPause(world, a)
		a.down = false
		a.sessions.close(USER)
		expect.equal(marker(world), "before outage")
		expect.equal(world.fake.records[KEY].session, nil)
	end)

	t.test("accepts the configured timings", function()
		expect.equal(Config.validate(Config), nil)
		expect.equal(Config.lockTimeout, 300)
		expect.equal(Config.sessions.leaseTimeout, 240)
	end)

	t.test("rejects unsafe combinations of timings", function()
		local function with(changes, sessionChanges)
			local config = {
				lockTimeout = Config.lockTimeout,
				tickSeconds = Config.tickSeconds,
				sessions = table.clone(Config.sessions),
			}
			for key, value in changes do
				config[key] = value
			end
			for key, value in sessionChanges or {} do
				config.sessions[key] = value
			end
			return Config.validate(config)
		end
		expect.equal(with({ lockTimeout = 600 }), nil)
		expect.truthy(with({ lockTimeout = 299 }))
		expect.truthy(with({}, { leaseTimeout = 241 }))
		expect.truthy(with({}, { autosaveInterval = 120 }))
		expect.truthy(with({}, { pausedSaveInterval = 0 }))
		expect.truthy(with({ tickSeconds = 0 }))
		expect.truthy(with({}, { jitter = -1 }))
		expect.truthy(with({}, { releaseDelays = { 10, 20 } }))
		expect.truthy(with({}, { leaseTimeout = 0 / 0 }))
	end)

	t.test("reports every missing or non-numeric timing instead of accepting it", function()
		local function broken(mutate)
			local config = {
				lockTimeout = Config.lockTimeout,
				tickSeconds = Config.tickSeconds,
				sessions = table.clone(Config.sessions),
			}
			mutate(config)
			return config
		end
		local top = { "lockTimeout", "tickSeconds" }
		local session = {
			"loadDelays",
			"releaseDelays",
			"jitter",
			"retryCooldown",
			"autosaveInterval",
			"pausedSaveInterval",
			"leaseTimeout",
		}
		local problems = {}
		local function check(label, config)
			local ok, reason = pcall(Config.validate, config)
			if not ok then
				table.insert(problems, label .. " raised")
			elseif reason == nil then
				table.insert(problems, label .. " accepted")
			end
		end
		for _, value in { "nil", "text" } do
			local replacement = if value == "text" then "10" else nil
			for _, name in top do
				check(name .. "=" .. value, broken(function(config)
					config[name] = replacement
				end))
			end
			for _, name in session do
				check(name .. "=" .. value, broken(function(config)
					config.sessions[name] = replacement
				end))
			end
		end
		for _, name in { "loadDelays", "releaseDelays" } do
			for label, list in { negative = { -1 }, text = { "2" }, nan = { 0 / 0 } } do
				check(name .. " " .. label, broken(function(config)
					config.sessions[name] = list
				end))
			end
		end
		table.sort(problems)
		expect.equal(table.concat(problems, "; "), "")
	end)
end

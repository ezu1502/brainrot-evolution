-- Contract tests for ServerScriptService.Server.platform.PlayerData.PlayerSessions.
-- Time is fake: sleep() advances the clock and yields a single frame.
return function(t)
	local PlayerData = game:GetService("ServerScriptService").Server.platform.PlayerData
	local PlayerSessions = require(PlayerData.PlayerSessions)
	local SessionStore = require(PlayerData.SessionStore)
	local Schema = require(PlayerData.Schema)
	local FakeStore = require(game:GetService("ServerStorage").UnitTest.Support.FakeStore)
	local expect = t.expect

	local USER, KEY = 1, "player_1"

	local function setup(options)
		options = options or {}
		local env = {
			fake = FakeStore(),
			time = 1000,
			sleeps = {}, -- backoff waits only
			changes = {},
			random = options.random or 0,
		}
		local ids = 0

		env.store = SessionStore.new({
			update = env.fake.update,
			now = function()
				return env.time
			end,
			schema = Schema,
			lockTimeout = 300,
		})
		env.sessions = PlayerSessions.new({
			store = env.store,
			validate = Schema.validate,
			config = {
				loadDelays = { 2, 4, 8, 16 },
				releaseDelays = { 1, 2, 4, 8 },
				jitter = 0.25,
				retryCooldown = 30,
				autosaveInterval = 60,
				pausedSaveInterval = 15,
				leaseTimeout = 240,
			},
			clock = function()
				return env.time
			end,
			sleep = function(seconds)
				env.time += seconds
				if seconds >= 0.5 then
					table.insert(env.sleeps, seconds)
					if env.onBackoff then
						env.onBackoff(#env.sleeps)
					end
				end
				task.wait()
			end,
			spawn = function(callback)
				task.spawn(callback)
			end,
			random = function()
				return env.random
			end,
			newSessionId = function()
				ids += 1
				return "server-a-" .. ids
			end,
			keyFor = function(userId)
				return "player_" .. userId
			end,
			onChanged = function(userId)
				local view = env.sessions.view(userId)
				table.insert(env.changes, view and view.status)
			end,
			onLoaded = function(draft)
				draft.meta.sessionCount += 1
			end,
			log = function() end,
		})
		return env
	end

	local function seed(env, count, session)
		env.fake.records[KEY] = {
			format = "BrainrotProfile",
			schemaVersion = 1,
			data = { meta = { createdAt = 5, sessionCount = count } },
			session = session,
		}
	end

	local function stored(env)
		return env.fake.records[KEY]
	end

	local function addMarker(value)
		return function(draft)
			draft.marker = value
		end
	end

	local function waitUntil(condition)
		for _ = 1, 600 do
			if condition() then
				return
			end
			task.wait()
		end
		error("condition never became true", 2)
	end

	local function settle()
		for _ = 1, 10 do
			task.wait()
		end
	end

	local function expectStatus(env, status, reason)
		local view = env.sessions.view(USER)
		local actual = view and view.status
		if actual ~= status or (reason and view.reason ~= reason) then
			error(`expected {status} {reason or ""}, got {actual} {view and view.reason or ""}`, 2)
		end
	end

	-- Loading

	t.test("becomes ready with the stored data and applies onLoaded", function()
		local env = setup()
		seed(env, 4)
		env.sessions.open(USER)
		expectStatus(env, "ready")
		expect.equal(env.sessions.get(USER).meta.sessionCount, 5)
		expect.equal(env.sessions.get(USER).meta.createdAt, 5)
	end)

	t.test("retries temporary failures with growing waits", function()
		local env = setup()
		seed(env, 4)
		env.fake.failNext(2)
		env.sessions.open(USER)
		expectStatus(env, "ready")
		expect.equal(env.fake.requests, 3)
		expect.equal(table.concat(env.sleeps, ","), "2,4")
	end)

	t.test("jitter stretches waits by at most a quarter", function()
		local env = setup({ random = 1 })
		env.fake.down = true
		env.sessions.open(USER)
		expect.equal(table.concat(env.sleeps, ","), "2.5,5,10,20")
	end)

	t.test("stops after five attempts and stays blocked", function()
		local env = setup()
		seed(env, 4)
		env.fake.down = true
		env.sessions.open(USER)
		expectStatus(env, "failed", "unavailable")
		expect.equal(env.fake.requests, 5)

		env.time += 3600
		for _ = 1, 20 do
			env.sessions.tick()
		end
		settle()
		expect.equal(env.fake.requests, 5)
		expectStatus(env, "failed")
		expect.equal(env.sessions.view(USER).data, nil)
		expect.equal(env.sessions.get(USER), nil)
		expect.equal(env.fake.writes, 0)
		expect.equal(stored(env).data.meta.sessionCount, 4)
	end)

	t.test("never runs a mutator before data is loaded", function()
		local env = setup()
		local ran = false
		local function mutator()
			ran = true
		end
		expect.falsy(env.sessions.update(USER, mutator))

		env.fake.gate = true
		task.spawn(env.sessions.open, USER)
		expectStatus(env, "loading")
		expect.falsy(env.sessions.update(USER, mutator))
		expect.equal(env.sessions.get(USER), nil)

		env.fake.down = true
		env.fake.gate = false
		waitUntil(function()
			return env.sessions.view(USER).status == "failed"
		end)
		expect.falsy(env.sessions.update(USER, mutator))
		expect.falsy(ran)
	end)

	t.test("does not retry records it cannot accept", function()
		for reason, record in
			{
				corrupt = "garbage",
				newer = { format = "BrainrotProfile", schemaVersion = 99, data = {} },
			}
		do
			local env = setup()
			env.fake.records[KEY] = record
			env.sessions.open(USER)
			expectStatus(env, "failed", reason)
			expect.equal(env.fake.requests, 1)
			expect.equal(env.fake.writes, 0)
		end
	end)

	t.test("gets in when another server releases during the retries", function()
		local env = setup()
		seed(env, 4, { id = "server-b", updatedAt = 1000 })
		env.onBackoff = function(count)
			if count == 2 then
				-- The other server writes data of the current version.
				local data = Schema.default(5)
				data.meta.sessionCount = 9
				env.store.release(KEY, USER, "server-b", data)
			end
		end
		env.sessions.open(USER)
		expectStatus(env, "ready")
		expect.equal(env.sessions.get(USER).meta.sessionCount, 10)
	end)

	t.test("reports a lock that outlasts the retries without touching it", function()
		local env = setup()
		seed(env, 4, { id = "server-b", updatedAt = 1000 })
		env.sessions.open(USER)
		expectStatus(env, "failed", "locked")
		env.sessions.close(USER)
		expect.equal(env.fake.writes, 0)
		expect.equal(stored(env).session.id, "server-b")
	end)

	t.test("manual retry waits for the cooldown and then recovers", function()
		local env = setup()
		seed(env, 4)
		env.fake.down = true
		env.sessions.open(USER)
		env.fake.down = false

		expect.falsy(env.sessions.retry(USER))
		expect.equal(env.fake.requests, 5)
		expect.near(env.sessions.view(USER).retryIn, 30, 0.001)

		env.time += 30
		expect.truthy(env.sessions.retry(USER))
		expectStatus(env, "ready")
		expect.equal(env.sessions.get(USER).meta.sessionCount, 5)
	end)

	t.test("manual retry is refused unless the load failed", function()
		local env = setup()
		expect.falsy(env.sessions.retry(USER))
		env.fake.gate = true
		task.spawn(env.sessions.open, USER)
		expect.falsy(env.sessions.retry(USER))
		env.fake.gate = false
		waitUntil(function()
			return env.sessions.view(USER).status == "ready"
		end)
		expect.falsy(env.sessions.retry(USER))
		expect.equal(env.fake.requests, 1)
	end)

	t.test("recovers its own lock after writes that reported failure", function()
		local env = setup()
		env.fake.failNext(5, "ambiguous")
		env.sessions.open(USER)
		expectStatus(env, "failed")
		env.time += 30
		env.sessions.retry(USER)
		expectStatus(env, "ready")
	end)

	-- Updates

	t.test("update swaps in new frozen data and notifies", function()
		local env = setup()
		env.sessions.open(USER)
		local before = env.sessions.get(USER)
		local changes = #env.changes
		expect.truthy(env.sessions.update(USER, addMarker("x")))
		local after = env.sessions.get(USER)
		expect.equal(after.marker, "x")
		expect.equal(before.marker, nil)
		expect.equal(#env.changes, changes + 1)
		expect.throws(function()
			after.meta.sessionCount = 100
		end)
	end)

	t.test("a failing, yielding or invalid mutator changes nothing", function()
		local env = setup()
		env.sessions.open(USER)
		local before = env.sessions.get(USER)
		local mutators = {
			function(draft)
				draft.marker = 1
				error("boom")
			end,
			function(draft)
				draft.marker = 1
				task.wait()
			end,
			function(draft)
				draft.meta.sessionCount = -1
			end,
			function()
				env.sessions.update(USER, addMarker("nested"))
			end,
		}
		for _, mutator in mutators do
			expect.throws(function()
				env.sessions.update(USER, mutator)
			end)
			expect.equal(env.sessions.get(USER), before)
		end
		settle()
		expect.truthy(env.sessions.update(USER, addMarker("still works")))
	end)

	-- Sections (Phase 6): an update may declare the only sections it changes.

	t.test("an update with sections copies only those; the others stay the same tables", function()
		local env = setup()
		env.sessions.open(USER)
		local before = env.sessions.get(USER)
		expect.truthy(env.sessions.update(USER, function(draft)
			draft.stats.rebirths = 7
		end, { "stats" }))
		local after = env.sessions.get(USER)
		expect.equal(after.stats.rebirths, 7)
		expect.equal(before.stats.rebirths, 0)
		expect.truthy(rawequal(after.meta, before.meta))
		expect.falsy(rawequal(after.stats, before.stats))
		expect.throws(function()
			after.stats.rebirths = 100
		end)
		expect.throws(function()
			after.newSection = {}
		end)
	end)

	t.test("touching a section it did not declare refuses the whole update", function()
		local env = setup()
		env.sessions.open(USER)
		local before = env.sessions.get(USER)
		local mutators = {
			function(draft) -- write inside it
				draft.stats.rebirths = 5
				draft.meta.sessionCount = 99
			end,
			function(draft) -- replace it
				draft.stats.rebirths = 5
				draft.meta = { createdAt = 1, sessionCount = 1 }
			end,
			function(draft) -- remove it
				draft.stats.rebirths = 5
				draft.meta = nil
			end,
			function(draft) -- add one
				draft.stats.rebirths = 5
				draft.collection = {}
			end,
		}
		for _, mutator in mutators do
			expect.throws(function()
				env.sessions.update(USER, mutator, { "stats" })
			end)
			expect.truthy(rawequal(env.sessions.get(USER), before))
		end
		settle()
		expect.equal(env.sessions.get(USER).stats.rebirths, 0)
	end)

	t.test("a declared section is still checked, and may be new", function()
		local env = setup()
		env.sessions.open(USER)
		local before = env.sessions.get(USER)
		expect.throws(function()
			env.sessions.update(USER, function(draft)
				draft.stats.power = "not a number"
			end, { "stats" })
		end)
		expect.truthy(rawequal(env.sessions.get(USER), before))
		expect.throws(function()
			env.sessions.update(USER, function() end, { 1 } :: any)
		end)
		expect.truthy(env.sessions.update(USER, function(draft)
			draft.collection = { first = 1 }
		end, { "collection" }))
		expect.equal(env.sessions.get(USER).collection.first, 1)
	end)

	t.test("outside references cannot reach a declared section", function()
		local env = setup()
		env.sessions.open(USER)
		local mine = { 1 }
		local kept = nil
		env.sessions.update(USER, function(draft)
			draft.stats.list = mine
			kept = draft
		end, { "stats" })
		mine[1] = 2
		kept.stats.list = { 3 }
		expect.equal(env.sessions.get(USER).stats.list[1], 1)
	end)

	t.test("references kept by a caller cannot change stored data", function()
		local env = setup()
		env.sessions.open(USER)
		local mine = { 1 }
		env.sessions.update(USER, addMarker(mine))
		mine[2] = 2
		expect.equal(#env.sessions.get(USER).marker, 1)
	end)

	-- Saving and the lease

	t.test("commit saves now and says whether it is stored (purchases, Phase 9)", function()
		local env = setup()
		env.sessions.open(USER)
		env.sessions.update(USER, addMarker("bought"))
		expect.truthy(env.sessions.commit(USER))
		expect.equal(stored(env).data.marker, "bought")
		env.sessions.update(USER, addMarker("again"))
		env.fake.down = true
		expect.falsy(env.sessions.commit(USER))
		env.fake.down = false
		expect.truthy(env.sessions.commit(USER))
		expect.equal(stored(env).data.marker, "again")
		expect.falsy(env.sessions.commit(99)) -- no session
		env.sessions.freeze(USER)
		expect.truthy(env.sessions.commit(USER)) -- test tools: nothing written
	end)

	t.test("autosaves only when the interval has passed", function()
		local env = setup()
		env.sessions.open(USER)
		env.sessions.update(USER, addMarker("saved"))
		env.time += 59
		env.sessions.tick()
		settle()
		expect.equal(env.fake.requests, 1)
		env.time += 1
		env.sessions.tick()
		env.sessions.tick()
		settle()
		expect.equal(env.fake.requests, 2)
		expect.equal(stored(env).data.marker, "saved")
	end)

	t.test("pauses progress when saves stay unconfirmed, then resumes", function()
		local env = setup()
		env.sessions.open(USER)
		env.sessions.update(USER, addMarker("keep me"))
		env.fake.down = true
		for _ = 1, 4 do
			env.time += 60
			env.sessions.tick()
			settle()
		end
		expectStatus(env, "paused")
		expect.falsy(env.sessions.update(USER, addMarker("blocked")))
		expect.equal(env.sessions.get(USER), nil)
		expect.equal(env.sessions.view(USER).data.marker, "keep me")

		env.fake.down = false
		env.time += 15
		env.sessions.tick()
		settle()
		expectStatus(env, "ready")
		expect.equal(stored(env).data.marker, "keep me")
		expect.truthy(env.sessions.update(USER, addMarker("again")))
	end)

	t.test("enforces the lease even if no tick ran", function()
		local env = setup()
		env.sessions.open(USER)
		env.time += 240
		expect.falsy(env.sessions.update(USER, addMarker("late")))
		expectStatus(env, "paused")
	end)

	t.test("losing the lock discards memory and never overwrites", function()
		local env = setup()
		env.sessions.open(USER)
		env.sessions.update(USER, addMarker("stale copy"))

		seed(env, 77, { id = "server-b", updatedAt = env.time })
		env.sessions.save(USER)
		expectStatus(env, "failed", "lost")
		expect.equal(env.sessions.view(USER).data, nil)
		expect.falsy(env.sessions.update(USER, addMarker("no")))
		expect.equal(stored(env).data.meta.sessionCount, 77)
		expect.equal(stored(env).data.marker, nil)

		env.store.release(KEY, USER, "server-b")
		env.time += 30
		env.sessions.retry(USER)
		expect.equal(env.sessions.get(USER).meta.sessionCount, 78)
	end)

	-- Frozen sessions (test tools)

	t.test("a frozen session keeps its lock but never writes its data", function()
		local env = setup()
		env.sessions.open(USER)
		env.sessions.update(USER, addMarker("saved before"))
		env.sessions.save(USER)
		expect.equal(stored(env).data.marker, "saved before")

		expect.truthy(env.sessions.freeze(USER))
		expect.truthy(env.sessions.isFrozen(USER))
		expect.truthy(env.sessions.update(USER, addMarker("test only")))
		env.time += 60
		env.sessions.tick()
		settle()
		expect.equal(stored(env).data.marker, "saved before")
		expect.equal(stored(env).session.updatedAt, env.time) -- lock refreshed
		-- Saves keep the lock, so the session never pauses.
		for _ = 1, 5 do
			env.time += 60
			env.sessions.tick()
			settle()
		end
		expectStatus(env, "ready")

		env.sessions.close(USER)
		expect.equal(stored(env).data.marker, "saved before")
		expect.equal(stored(env).session, nil) -- unlocked
	end)

	t.test("only an open session can be frozen", function()
		local env = setup()
		expect.falsy(env.sessions.freeze(USER))
		expect.falsy(env.sessions.isFrozen(USER))
	end)

	-- Leaving

	t.test("close saves the latest data, unlocks and forgets", function()
		local env = setup()
		env.sessions.open(USER)
		env.sessions.update(USER, addMarker("final"))
		env.sessions.close(USER)
		expect.equal(stored(env).data.marker, "final")
		expect.equal(stored(env).session, nil)
		expect.equal(env.sessions.view(USER), nil)
		expect.falsy(env.sessions.update(USER, addMarker("after")))
	end)

	t.test("close retries the final save", function()
		local env = setup()
		env.sessions.open(USER)
		env.sessions.update(USER, addMarker("final"))
		env.fake.failNext(3)
		env.sessions.close(USER)
		expect.equal(stored(env).data.marker, "final")
		expect.equal(stored(env).session, nil)
	end)

	t.test("close gives up after a bounded number of attempts", function()
		local env = setup()
		env.sessions.open(USER)
		env.sessions.update(USER, addMarker("unsaved"))
		env.fake.down = true
		env.sessions.close(USER)
		expect.equal(env.fake.requests, 6)
		expect.equal(env.sessions.view(USER), nil)
		expect.equal(stored(env).data.marker, nil)
	end)

	t.test("close without a load does not write", function()
		local env = setup()
		seed(env, 4)
		env.fake.records[KEY] = "garbage"
		env.sessions.open(USER)
		env.sessions.close(USER)
		expect.equal(env.fake.requests, 1)
		expect.equal(stored(env), "garbage")
	end)

	t.test("leaving during a load request releases the lock it gets", function()
		local env = setup()
		seed(env, 4)
		env.fake.gate = true
		task.spawn(env.sessions.open, USER)
		task.spawn(env.sessions.close, USER)
		env.fake.gate = false
		waitUntil(function()
			return env.fake.requests == 2 and stored(env).session == nil
		end)
		settle()
		expect.equal(env.sessions.view(USER), nil)
		expect.equal(stored(env).data.meta.sessionCount, 4)
		expect.falsy(table.find(env.changes, "ready"))
	end)

	t.test("leaving during a backoff stops the load attempts", function()
		local env = setup()
		env.fake.failNext(1)
		task.spawn(env.sessions.open, USER)
		env.sessions.close(USER)
		settle()
		-- One load attempt plus the unlock-only request.
		expect.equal(env.fake.requests, 2)
		expect.equal(env.sessions.view(USER), nil)
		expect.equal(env.fake.writes, 0)
	end)

	t.test("leaving after an ambiguous load removes the orphan lock", function()
		local env = setup()
		seed(env, 4)
		env.fake.failNext(5, "ambiguous")
		env.sessions.open(USER)
		expect.truthy(stored(env).session ~= nil)
		env.sessions.close(USER)
		expect.equal(stored(env).session, nil)
		expect.equal(stored(env).data.meta.sessionCount, 4)
	end)

	t.test("a quick rejoin waits for the previous final save", function()
		local env = setup()
		env.sessions.open(USER)
		env.sessions.update(USER, addMarker("from first visit"))
		env.fake.gate = true
		task.spawn(env.sessions.close, USER)
		task.spawn(env.sessions.open, USER)
		settle()
		expect.equal(env.fake.waiting, 1)
		env.fake.gate = false
		waitUntil(function()
			local view = env.sessions.view(USER)
			return view ~= nil and view.status == "ready"
		end)
		expect.equal(env.sessions.get(USER).marker, "from first visit")
		expect.equal(env.sessions.get(USER).meta.sessionCount, 2)
	end)

	t.test("leaving again cancels a waiting rejoin", function()
		local env = setup()
		env.sessions.open(USER)
		env.fake.gate = true
		task.spawn(env.sessions.close, USER)
		task.spawn(env.sessions.open, USER)
		task.spawn(env.sessions.close, USER)
		env.fake.gate = false
		settle()
		settle()
		expect.equal(env.sessions.view(USER), nil)
		expect.equal(env.fake.requests, 2)
		expect.equal(stored(env).session, nil)
	end)

	t.test("an in-flight save cannot land after the final one", function()
		local env = setup()
		env.sessions.open(USER)
		env.sessions.update(USER, addMarker("older"))
		env.fake.gate = true
		task.spawn(env.sessions.save, USER)
		env.sessions.update(USER, addMarker("newer"))
		task.spawn(env.sessions.close, USER)
		settle()
		expect.equal(env.fake.waiting, 1)
		env.fake.gate = false
		waitUntil(function()
			return stored(env).session == nil
		end)
		expect.equal(stored(env).data.marker, "newer")
	end)

	t.test("shutdown saves everyone and refuses new loads", function()
		local env = setup()
		for userId = 1, 3 do
			env.sessions.open(userId)
			env.sessions.update(userId, addMarker(userId))
		end
		env.sessions.closeAll()
		for userId = 1, 3 do
			local record = env.fake.records["player_" .. userId]
			expect.equal(record.data.marker, userId)
			expect.equal(record.session, nil)
		end
		local requests = env.fake.requests
		env.sessions.open(4)
		expect.equal(env.sessions.view(4), nil)
		expect.equal(env.fake.requests, requests)
	end)
end

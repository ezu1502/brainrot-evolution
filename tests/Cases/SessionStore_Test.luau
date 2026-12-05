-- Contract tests for ServerScriptService.Server.platform.PlayerData.SessionStore.
return function(t)
	local PlayerData = game:GetService("ServerScriptService").Server.platform.PlayerData
	local SessionStore = require(PlayerData.SessionStore)
	local Schema = require(PlayerData.Schema)
	local FakeStore = require(game:GetService("ServerStorage").UnitTest.Support.FakeStore)
	local expect = t.expect

	local KEY, USER = "player_1", 1

	local function setup(schema)
		local env = { fake = FakeStore(), time = 1000 }
		env.store = SessionStore.new({
			update = env.fake.update,
			now = function()
				return env.time
			end,
			schema = schema or Schema,
			lockTimeout = 300,
		})
		return env
	end

	-- Records and data of the current version unless a test says otherwise.
	local function envelope(data, session, version)
		return { format = "BrainrotProfile", schemaVersion = version or Schema.VERSION, data = data, session = session }
	end

	local function validData(count)
		local data = Schema.default(5)
		data.meta.sessionCount = count or 3
		return data
	end

	local function expectFailure(result, reason)
		if result.ok or result.reason ~= reason then
			error(`expected failure "{reason}", got ok={result.ok} reason={result.reason} {result.detail or ""}`, 2)
		end
		expect.equal(result.data, nil)
	end

	t.test("creates and locks a default profile for a new player", function()
		local env = setup()
		local result = env.store.acquire(KEY, USER, "a")
		expect.truthy(result.ok)
		expect.equal(result.data.meta.createdAt, 1000)
		local record = env.fake.records[KEY]
		expect.equal(record.session.id, "a")
		expect.equal(record.session.updatedAt, 1000)
		expect.equal(env.fake.userIds[KEY][1], USER)
	end)

	t.test("loads existing data unchanged", function()
		local env = setup()
		env.fake.records[KEY] = envelope(validData(7))
		local result = env.store.acquire(KEY, USER, "a")
		expect.equal(result.data.meta.sessionCount, 7)
		expect.equal(result.data.meta.createdAt, 5)
	end)

	t.test("a failed request never yields data or writes", function()
		local env = setup()
		env.fake.records[KEY] = envelope(validData(7))
		env.fake.failNext(1)
		expectFailure(env.store.acquire(KEY, USER, "a"), "unavailable")
		expect.equal(env.fake.writes, 0)
		expect.equal(env.fake.records[KEY].data.meta.sessionCount, 7)
	end)

	t.test("leaves unrecognized records untouched", function()
		local broken = {
			"a string",
			42,
			{},
			{ meta = { createdAt = 1, sessionCount = 1 } },
			{ format = "Other", schemaVersion = 1, data = validData() },
			envelope(nil),
			envelope("text"),
			envelope({}),
			envelope({ meta = { createdAt = 1, sessionCount = -1 } }),
			envelope(validData(), "not a session"),
			envelope(validData(), nil, 0),
			envelope(validData(), nil, 1.5),
		}
		for index, record in broken do
			local env = setup()
			env.fake.records[KEY] = record
			local result = env.store.acquire(KEY, USER, "a")
			if result.ok or result.reason ~= "corrupt" or env.fake.writes ~= 0 then
				error(`record {index} was not refused: ok={result.ok} reason={result.reason}`)
			end
		end
	end)

	t.test("refuses data saved by a newer version", function()
		local env = setup()
		env.fake.records[KEY] = envelope(validData(), nil, Schema.VERSION + 1)
		expectFailure(env.store.acquire(KEY, USER, "a"), "newer")
		expect.equal(env.fake.writes, 0)
	end)

	t.test("respects another session's live lock", function()
		local env = setup()
		env.fake.records[KEY] = envelope(validData(), { id = "other", updatedAt = 1000 - 299 })
		expectFailure(env.store.acquire(KEY, USER, "a"), "locked")
		expect.equal(env.fake.writes, 0)
	end)

	t.test("a lock stamped in the future still counts as live", function()
		local env = setup()
		env.fake.records[KEY] = envelope(validData(), { id = "other", updatedAt = 1100 })
		expectFailure(env.store.acquire(KEY, USER, "a"), "locked")
	end)

	t.test("takes over an expired lock", function()
		local env = setup()
		env.fake.records[KEY] = envelope(validData(), { id = "other", updatedAt = 1000 - 300 })
		expect.truthy(env.store.acquire(KEY, USER, "a").ok)
		expect.equal(env.fake.records[KEY].session.id, "a")
	end)

	t.test("recognizes its own lock after an ambiguous failure", function()
		local env = setup()
		env.fake.failNext(1, "ambiguous")
		expectFailure(env.store.acquire(KEY, USER, "a"), "unavailable")
		expect.truthy(env.store.acquire(KEY, USER, "a").ok)
	end)

	t.test("rechecks the lock when the store reruns the update", function()
		local env = setup()
		env.fake.records[KEY] = envelope(validData())
		env.fake.interfere = function()
			env.fake.records[KEY] = envelope(validData(99), { id = "other", updatedAt = 1000 })
		end
		expectFailure(env.store.acquire(KEY, USER, "a"), "locked")
		expect.equal(env.fake.records[KEY].data.meta.sessionCount, 99)
	end)

	t.test("saves data and refreshes the lock", function()
		local env = setup()
		env.store.acquire(KEY, USER, "a")
		env.time = 1060
		expect.truthy(env.store.save(KEY, USER, "a", validData(8)).ok)
		expect.equal(env.fake.records[KEY].data.meta.sessionCount, 8)
		expect.equal(env.fake.records[KEY].session.updatedAt, 1060)
	end)

	t.test("a session that lost the lock cannot save or release", function()
		local env = setup()
		env.store.acquire(KEY, USER, "a")
		env.time = 2000
		env.store.acquire(KEY, USER, "b")
		env.store.save(KEY, USER, "b", validData(50))
		expectFailure(env.store.save(KEY, USER, "a", validData(1)), "lost")
		expectFailure(env.store.release(KEY, USER, "a", validData(1)), "lost")
		expect.equal(env.fake.records[KEY].data.meta.sessionCount, 50)
		expect.equal(env.fake.records[KEY].session.id, "b")
	end)

	t.test("still cannot write after the new owner released", function()
		local env = setup()
		env.store.acquire(KEY, USER, "a")
		env.time = 2000
		env.store.acquire(KEY, USER, "b")
		env.store.release(KEY, USER, "b", validData(50))
		expectFailure(env.store.save(KEY, USER, "a", validData(1)), "lost")
		expect.equal(env.fake.records[KEY].data.meta.sessionCount, 50)
	end)

	t.test("never recreates a deleted record", function()
		local env = setup()
		env.store.acquire(KEY, USER, "a")
		env.fake.records[KEY] = nil
		expectFailure(env.store.save(KEY, USER, "a", validData()), "lost")
		expect.equal(env.fake.records[KEY], nil)
	end)

	t.test("does not overwrite a record that became unrecognized", function()
		local env = setup()
		env.store.acquire(KEY, USER, "a")
		env.fake.records[KEY] = "garbage"
		expectFailure(env.store.save(KEY, USER, "a", validData()), "corrupt")
		expect.equal(env.fake.records[KEY], "garbage")
	end)

	t.test("rejects invalid or unstorable data without a request", function()
		local env = setup()
		env.store.acquire(KEY, USER, "a")
		local requests = env.fake.requests
		local function with(extra)
			local data = validData()
			data.extra = extra
			return data
		end
		local invalid = {
			{},
			{ meta = { createdAt = 0 / 0, sessionCount = 1 } },
			with(math.huge),
			with(function() end),
			with({ 1, nil, 3 }),
			with({ 1, named = 2 }),
			with(string.char(255)),
		}
		for index, data in invalid do
			local result = env.store.save(KEY, USER, "a", data)
			if result.reason ~= "invalid" then
				error(`data {index} was accepted: {result.reason}`)
			end
		end
		expect.equal(env.fake.requests, requests)
	end)

	t.test("release writes the final data and frees the lock", function()
		local env = setup()
		env.store.acquire(KEY, USER, "a")
		expect.truthy(env.store.release(KEY, USER, "a", validData(12)).ok)
		expect.equal(env.fake.records[KEY].session, nil)
		expect.equal(env.fake.records[KEY].data.meta.sessionCount, 12)
		expect.truthy(env.store.acquire(KEY, USER, "b").ok)
	end)

	t.test("release without data keeps the stored data", function()
		local env = setup()
		env.store.acquire(KEY, USER, "a")
		env.store.save(KEY, USER, "a", validData(4))
		expect.truthy(env.store.release(KEY, USER, "a").ok)
		expect.equal(env.fake.records[KEY].data.meta.sessionCount, 4)
		expect.equal(env.fake.records[KEY].session, nil)
	end)

	t.test("returned data is a copy that cannot alter the store", function()
		local env = setup()
		local result = env.store.acquire(KEY, USER, "a")
		result.data.meta.sessionCount = 500
		expect.equal(env.fake.records[KEY].data.meta.sessionCount, 0)
	end)

	-- Migrations, using a fictitious version 3.
	local function schemaV3(secondStep)
		return {
			VERSION = 3,
			default = Schema.default,
			validate = Schema.validate,
			migrations = {
				[1] = function(data)
					data.first = true
					return data
				end,
				[2] = secondStep,
			},
		}
	end

	t.test("runs migrations in order and stores the new version", function()
		local env = setup(schemaV3(function(data)
			assert(data.first, "migration 1 must run first")
			data.second = true
			return data
		end))
		env.fake.records[KEY] = envelope(validData(), nil, 1)
		local result = env.store.acquire(KEY, USER, "a")
		expect.truthy(result.ok and result.data.second)
		expect.equal(env.fake.records[KEY].schemaVersion, 3)
	end)

	t.test("a failing migration leaves the record untouched", function()
		local env = setup(schemaV3(function()
			error("bad migration")
		end))
		env.fake.records[KEY] = envelope(validData(), nil, 1)
		expectFailure(env.store.acquire(KEY, USER, "a"), "migration")
		expect.equal(env.fake.writes, 0)
		expect.equal(env.fake.records[KEY].schemaVersion, 1)
		expect.equal(env.fake.records[KEY].data.first, nil)
	end)

	t.test("a missing or lossy migration leaves the record untouched", function()
		local missing = setup(schemaV3(nil))
		missing.fake.records[KEY] = envelope(validData(), nil, 1)
		expectFailure(missing.store.acquire(KEY, USER, "a"), "migration")

		local lossy = setup(schemaV3(function()
			return {}
		end))
		lossy.fake.records[KEY] = envelope(validData(), nil, 1)
		expectFailure(lossy.store.acquire(KEY, USER, "a"), "corrupt")
		expect.equal(missing.fake.writes + lossy.fake.writes, 0)
	end)

	-- The real migrations of the game, with the real Schema.
	local function versionOneRecord(session)
		return envelope({ meta = { createdAt = 5, sessionCount = 10 } }, session, 1)
	end

	t.test("a version 1 record loads, gains Power at zero and keeps everything else", function()
		local env = setup()
		env.fake.records[KEY] = versionOneRecord()
		local result = env.store.acquire(KEY, USER, "a")
		expect.truthy(result.ok)
		expect.equal(result.data.stats.power, "0e0")
		expect.equal(result.data.meta.createdAt, 5)
		expect.equal(result.data.meta.sessionCount, 10)
		local stored = env.fake.records[KEY]
		expect.equal(stored.schemaVersion, Schema.VERSION)
		expect.equal(stored.data.stats.power, "0e0")
		expect.equal(stored.data.meta.sessionCount, 10)
		expect.equal(stored.session.id, "a")
	end)

	t.test("a version 1 record locked by another server is not migrated", function()
		local env = setup()
		env.fake.records[KEY] = versionOneRecord({ id = "other", updatedAt = 1000 })
		expectFailure(env.store.acquire(KEY, USER, "a"), "locked")
		expect.equal(env.fake.writes, 0)
		expect.equal(env.fake.records[KEY].schemaVersion, 1)
		expect.equal(env.fake.records[KEY].data.stats, nil)
	end)

	t.test("a version 1 record that already has stats is refused and left untouched", function()
		local env = setup()
		local record = versionOneRecord()
		record.data.stats = { power = "5e0" }
		env.fake.records[KEY] = record
		expectFailure(env.store.acquire(KEY, USER, "a"), "migration")
		expect.equal(env.fake.writes, 0)
		expect.equal(env.fake.records[KEY].data.stats.power, "5e0")
	end)
end

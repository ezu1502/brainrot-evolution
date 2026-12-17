-- Integration test of the whole player data path, using the production
-- PlayerDataRuntime with in-memory stand-ins for everything external.
-- It never loads PlayerDataService, the only module that reaches DataStores.
-- HttpService is used only to encode and decode JSON locally.
return function(t)
	local HttpService = game:GetService("HttpService")
	local server = game:GetService("ServerScriptService").Server
	local PlayerDataRuntime = require(server.platform.PlayerData.PlayerDataRuntime)
	local Schema = require(server.platform.PlayerData.Schema)
	local Bootstrap = require(game:GetService("ReplicatedStorage").Shared.core.Bootstrap)
	local Contract = require(game:GetService("ReplicatedStorage").Shared.net.Contract)
	local expect = t.expect

	local function signal()
		local handlers = {}
		return {
			Connect = function(_, handler)
				table.insert(handlers, handler)
			end,
			fire = function(...)
				for _, handler in handlers do
					task.spawn(handler, ...)
				end
			end,
		}
	end

	local function fakePlayers()
		local list = {}
		local players = { PlayerAdded = signal(), PlayerRemoving = signal() }
		function players:GetPlayers()
			return table.clone(list)
		end
		function players:GetPlayerByUserId(userId)
			for _, player in list do
				if player.UserId == userId then
					return player
				end
			end
			return nil
		end
		function players.add(userId, silent)
			local player = { UserId = userId }
			table.insert(list, player)
			if not silent then
				players.PlayerAdded.fire(player)
			end
			return player
		end
		function players.remove(player)
			players.PlayerRemoving.fire(player)
			table.remove(list, table.find(list, player))
		end
		return players
	end

	-- Behaves like GlobalDataStore:UpdateAsync, keeping each value as JSON.
	local function fakeDataStore()
		local store = {
			json = {},
			userIds = {},
			requests = 0,
			down = false, -- requests raise and write nothing
			returnsNothing = false, -- writes, but returns nil
		}
		function store:UpdateAsync(key, transform)
			store.requests += 1
			if store.down then
				error("simulated outage")
			end
			local old = store.json[key]
			local value, userIds = transform(if old then HttpService:JSONDecode(old) else nil)
			if value == nil then
				return nil
			end
			store.json[key] = HttpService:JSONEncode(value)
			store.userIds[key] = userIds
			if store.returnsNothing then
				return nil
			end
			return HttpService:JSONDecode(store.json[key])
		end
		function store.record(userId)
			local text = store.json["player_" .. userId]
			return if text then HttpService:JSONDecode(text) else nil
		end
		return store
	end

	-- One game server. `shared` carries what outlives a server.
	local function newServer(shared)
		local server_ = {
			players = fakePlayers(),
			sent = {}, -- { userId, payload } in order
			handlers = {},
			logs = {},
			storeNames = {},
			unpublished = false,
			bound = {},
			-- Grouped state sends (StateSender): run at once by default, so the
			-- tests below see every change; manual mode keeps them in `delayed`
			-- until runDelayed(), to test the grouping through the real runtime.
			manualDelay = false,
			delayed = {},
		}
		local tick
		local ids = 0

		local runtime = PlayerDataRuntime.new({
			players = server_.players,
			net = {
				on = function(name, handler)
					assert(Contract.toServer[name], "undeclared inbound remote " .. name)
					assert(not server_.handlers[name], "handler bound twice " .. name)
					server_.handlers[name] = handler
				end,
				send = function(name, player, payload)
					assert(table.find(Contract.toClient, name), "undeclared outbound remote " .. name)
					-- A remote delivers a copy.
					local copy = HttpService:JSONDecode(HttpService:JSONEncode(payload))
					table.insert(server_.sent, { userId = player.UserId, payload = copy })
				end,
			},
			getDataStore = function(name)
				table.insert(server_.storeNames, name)
				if server_.unpublished then
					error("You must publish this place to the web to access DataStore.")
				end
				return shared.dataStore
			end,
			bindToClose = function(callback)
				table.insert(server_.bound, callback)
			end,
			newSessionId = function()
				ids += 1
				return shared.nextServerName() .. "-" .. ids
			end,
			now = function()
				return shared.time
			end,
			clock = function()
				return shared.time
			end,
			sleep = function(seconds)
				shared.time += seconds
				task.wait()
			end,
			spawn = function(callback)
				task.spawn(callback)
			end,
			delay = function(_seconds, callback)
				if server_.manualDelay then
					table.insert(server_.delayed, callback)
				else
					callback()
				end
			end,
			every = function(seconds, callback)
				assert(not tick, "only one periodic loop expected")
				tick = { seconds = seconds, callback = callback }
			end,
			random = function()
				return 0
			end,
			log = function(message)
				table.insert(server_.logs, message)
			end,
		})
		server_.runtime = runtime

		-- Started exactly as Main does, which also checks nothing yields.
		function server_.boot()
			Bootstrap.run({ { name = "PlayerData", module = runtime :: any } })
		end

		-- Lets time pass, running the periodic loop as the service would.
		function server_.advance(seconds)
			for _ = 1, seconds // tick.seconds do
				shared.time += tick.seconds
				tick.callback()
				task.wait()
			end
		end

		-- The states the player's client ends up with, message by message: it
		-- rebuilds the data like the real client (Shared.net.StateDelta). A
		-- message that does not follow the one before fails the test.
		function server_.statesFor(player)
			local StateDelta = require(game:GetService("ReplicatedStorage").Shared.net.StateDelta)
			local result = {}
			local seq, data = nil, nil
			for _, message in server_.sent do
				if message.userId == player.UserId then
					local payload = message.payload
					local ok, rebuilt, newSeq = StateDelta.decode(seq, data, payload)
					assert(ok, `message {payload.seq} does not follow {tostring(seq)}`)
					seq, data = newSeq, rebuilt
					table.insert(result, {
						status = payload.status,
						reason = payload.reason,
						retryIn = payload.retryIn,
						data = data,
						payload = payload,
					})
				end
			end
			return result
		end

		function server_.state(player)
			local states = server_.statesFor(player)
			return states[#states]
		end

		function server_.client(player, remote)
			server_.handlers[remote](player)
		end

		-- Runs the grouped sends kept in manual mode.
		function server_.runDelayed()
			local callbacks = server_.delayed
			server_.delayed = {}
			for _, callback in callbacks do
				callback()
			end
		end

		return server_
	end

	local function newShared()
		local servers = 0
		return {
			time = 100000,
			dataStore = fakeDataStore(),
			nextServerName = function()
				servers += 1
				return "session" .. servers
			end,
		}
	end

	local function setup()
		local shared = newShared()
		local game_ = newServer(shared)
		game_.boot()
		return game_, shared.dataStore, shared
	end

	local function waitUntil(label, condition)
		for _ = 1, 600 do
			if condition() then
				return
			end
			task.wait()
		end
		error("never happened: " .. label, 2)
	end

	local function waitStatus(game_, player, status)
		waitUntil("status " .. status, function()
			local state = game_.state(player)
			return state ~= nil and state.status == status
		end)
		return game_.state(player)
	end

	local function waitReleased(store, userId)
		waitUntil("lock released", function()
			local record = store.record(userId)
			return record ~= nil and record.session == nil
		end)
	end

	local function setMarker(value)
		return function(draft)
			draft.marker = value
		end
	end

	t.test("boots with both declared remotes and touches no storage", function()
		local game_, store = setup()
		expect.truthy(game_.handlers.RequestSync and game_.handlers.RetryLoad)
		expect.equal(#game_.bound, 1)
		expect.equal(#game_.storeNames, 0)
		expect.equal(store.requests, 0)
	end)

	t.test("goes through loading, ready, change, save and leave", function()
		local game_, store = setup()
		local player = game_.players.add(11)

		-- loading -> ready
		local ready = waitStatus(game_, player, "ready")
		local states = game_.statesFor(player)
		expect.equal(states[1].status, "loading")
		expect.equal(states[1].data, nil)
		expect.equal(ready.data.meta.sessionCount, 1)
		expect.equal(table.concat(game_.storeNames, ","), "PlayerData")
		expect.truthy(store.record(11).session ~= nil)
		expect.equal(store.userIds["player_11"][1], 11)

		-- change: applied in memory and replicated, not yet stored
		expect.truthy(game_.runtime.update(player, setMarker("first")))
		expect.equal(game_.runtime.get(player).marker, "first")
		expect.equal(game_.state(player).data.marker, "first")
		expect.equal(store.record(11).data.marker, nil)

		-- save: the autosave writes it and keeps the lock
		game_.advance(65)
		expect.equal(store.record(11).data.marker, "first")
		expect.equal(store.record(11).data.meta.sessionCount, 1)
		expect.truthy(store.record(11).session ~= nil)

		-- leave: the last change is written and the lock released
		game_.runtime.update(player, setMarker("last"))
		game_.players.remove(player)
		waitReleased(store, 11)
		expect.equal(store.record(11).data.marker, "last")
		expect.equal(store.record(11).format, "BrainrotProfile")
		expect.equal(store.record(11).schemaVersion, Schema.VERSION)
		expect.equal(game_.runtime.get(player), nil)
		expect.falsy(game_.runtime.update(player, setMarker("after leaving")))
		expect.equal(#game_.logs, 0)
	end)

	t.test("keeps the data on the next visit to another server", function()
		local first, store, shared = setup()
		local player = first.players.add(11)
		waitStatus(first, player, "ready")
		first.runtime.update(player, setMarker("persisted"))
		local createdAt = first.runtime.get(player).meta.createdAt
		first.players.remove(player)
		waitReleased(store, 11)

		shared.time += 500
		local second = newServer(shared)
		second.boot()
		local again = second.players.add(11)
		local ready = waitStatus(second, again, "ready")
		expect.equal(ready.data.marker, "persisted")
		expect.equal(ready.data.meta.createdAt, createdAt)
		expect.equal(ready.data.meta.sessionCount, 2)
	end)

	t.test("keeps a second server out until the first one lets go", function()
		local first, store, shared = setup()
		local player = first.players.add(11)
		waitStatus(first, player, "ready")
		first.runtime.update(player, setMarker("from the first server"))

		local second = newServer(shared)
		second.boot()
		local clone = second.players.add(11)
		local failed = waitStatus(second, clone, "failed")
		expect.equal(failed.reason, "locked")
		expect.falsy(second.runtime.update(clone, setMarker("no")))

		first.players.remove(player)
		waitReleased(store, 11)
		shared.time += 31
		second.client(clone, "RetryLoad")
		local ready = waitStatus(second, clone, "ready")
		expect.equal(ready.data.marker, "from the first server")
	end)

	t.test("loads players who were already there at start", function()
		local shared = newShared()
		local game_ = newServer(shared)
		local player = game_.players.add(5, true)
		game_.boot()
		waitStatus(game_, player, "ready")
	end)

	t.test("beforeClose: a feature writes what it kept just before the last save, on leaving and on shutdown (Phase 10.5)", function()
		local game_, store = setup()
		game_.runtime.beforeClose(function(player)
			-- What Questing does with the counts kept in memory.
			assert(game_.runtime.update(player, setMarker(`kept {player.UserId}`)), "data already closed")
		end)
		local one, two = game_.players.add(1), game_.players.add(2)
		waitStatus(game_, one, "ready")
		waitStatus(game_, two, "ready")
		game_.players.remove(one)
		waitReleased(store, 1)
		expect.equal(store.record(1).data.marker, "kept 1")
		game_.bound[1]() -- shutdown with the other one still here
		expect.equal(store.record(2).data.marker, "kept 2")
	end)

	t.test("saves and releases everyone on shutdown", function()
		local game_, store = setup()
		local one, two = game_.players.add(1), game_.players.add(2)
		waitStatus(game_, one, "ready")
		waitStatus(game_, two, "ready")
		game_.runtime.update(one, setMarker("one"))
		game_.runtime.update(two, setMarker("two"))

		game_.bound[1]() -- BindToClose returns only when everything is done
		expect.equal(store.record(1).data.marker, "one")
		expect.equal(store.record(2).data.marker, "two")
		expect.equal(store.record(1).session, nil)
		expect.equal(store.record(2).session, nil)

		local requests = store.requests
		local late = game_.players.add(3)
		game_.advance(120)
		expect.equal(store.requests, requests)
		expect.equal(game_.runtime.get(late), nil)
	end)

	t.test("stays blocked during an outage and recovers on request", function()
		local game_, store, shared = setup()
		store.down = true
		local player = game_.players.add(11)
		local failed = waitStatus(game_, player, "failed")
		expect.equal(failed.reason, "unavailable")
		expect.equal(failed.data, nil)
		expect.near(failed.retryIn, 30, 0.001)
		expect.equal(store.requests, 5)

		local ran = false
		expect.falsy(game_.runtime.update(player, function()
			ran = true
		end))
		expect.falsy(ran)

		-- Too early: only the current state is sent again.
		store.down = false
		local sent = #game_.sent
		game_.client(player, "RetryLoad")
		expect.equal(#game_.sent, sent + 1)
		expect.equal(game_.state(player).status, "failed")
		expect.equal(store.requests, 5)

		shared.time += 30
		game_.client(player, "RetryLoad")
		waitStatus(game_, player, "ready")
	end)

	t.test("recovers when the DataStore could not even be obtained", function()
		local game_, store, shared = setup()
		game_.unpublished = true
		local player = game_.players.add(11)
		waitStatus(game_, player, "failed")
		expect.equal(store.requests, 0)

		game_.unpublished = false
		shared.time += 30
		game_.client(player, "RetryLoad")
		waitStatus(game_, player, "ready")
	end)

	t.test("does not trust a write that returns no value", function()
		local game_, store, shared = setup()
		store.returnsNothing = true
		local player = game_.players.add(11)
		local failed = waitStatus(game_, player, "failed")
		expect.equal(failed.reason, "unavailable")
		for _, state in game_.statesFor(player) do
			expect.truthy(state.status ~= "ready")
		end

		store.returnsNothing = false
		shared.time += 30
		game_.client(player, "RetryLoad")
		waitStatus(game_, player, "ready")
	end)

	t.test("pauses on failing saves and resumes only after a confirmed one", function()
		local game_, store = setup()
		local player = game_.players.add(11)
		waitStatus(game_, player, "ready")
		game_.runtime.update(player, setMarker("unsaved"))

		store.down = true
		game_.advance(240)
		expect.equal(game_.state(player).status, "paused")
		expect.equal(game_.runtime.get(player), nil)
		expect.falsy(game_.runtime.update(player, setMarker("blocked")))

		-- A write that reaches the store but is not confirmed changes nothing.
		store.down = false
		store.returnsNothing = true
		game_.advance(60)
		expect.equal(store.record(11).data.marker, "unsaved")
		expect.equal(game_.state(player).status, "paused")

		store.returnsNothing = false
		game_.advance(20)
		expect.equal(game_.state(player).status, "ready")
		expect.truthy(game_.runtime.update(player, setMarker("free again")))
	end)

	t.test("leaves an unrecognized record alone from join to leave", function()
		local game_, store = setup()
		local original = HttpService:JSONEncode({ format = "SomethingElse", coins = 5 })
		store.json["player_11"] = original
		local player = game_.players.add(11)
		local failed = waitStatus(game_, player, "failed")
		expect.equal(failed.reason, "corrupt")
		game_.players.remove(player)
		for _ = 1, 10 do
			task.wait()
		end
		expect.equal(store.requests, 1)
		expect.equal(store.json["player_11"], original)
	end)

	t.test("sends each player only their own state", function()
		local game_ = setup()
		local one, two = game_.players.add(1), game_.players.add(2)
		waitStatus(game_, one, "ready")
		waitStatus(game_, two, "ready")
		game_.runtime.update(one, setMarker("private to one"))
		local before = #game_.sent

		game_.client(two, "RequestSync")
		expect.equal(#game_.sent, before + 1)
		expect.equal(game_.sent[#game_.sent].userId, 2)
		for _, state in game_.statesFor(two) do
			expect.equal(state.data and state.data.marker, nil)
		end
	end)

	t.test("a stats-only change sends only stats; a sync sends everything", function()
		local game_ = setup()
		local player = game_.players.add(11)
		waitStatus(game_, player, "ready")
		local count = #game_.statesFor(player)
		game_.advance(1) -- past the grouping interval: sent at once
		expect.truthy(game_.runtime.update(player, function(draft)
			draft.stats.rebirths = 4
		end, { "stats" }))
		local states = game_.statesFor(player)
		expect.equal(#states, count + 1)
		local payload = states[#states].payload
		expect.equal(payload.full, nil)
		expect.truthy(payload.changed.stats ~= nil)
		expect.equal(payload.changed.meta, nil)
		expect.equal(states[#states].data.stats.rebirths, 4)
		expect.equal(states[#states].data.meta.sessionCount, 1) -- kept from before
		game_.client(player, "RequestSync")
		local synced = game_.state(player)
		expect.equal(synced.payload.full, true)
		expect.equal(synced.data.stats.rebirths, 4)
	end)

	t.test("groups rapid changes and always delivers the last one", function()
		local game_, _, shared = setup()
		game_.manualDelay = true
		local player = game_.players.add(11)
		waitStatus(game_, player, "ready")
		game_.runDelayed()
		local before = #game_.statesFor(player)

		-- The fake clock stands still: every change is inside the interval.
		for index = 1, 50 do
			expect.truthy(game_.runtime.update(player, setMarker("m" .. index)))
		end
		expect.equal(#game_.statesFor(player), before)
		expect.equal(#game_.delayed, 1) -- one grouped send, however many changes
		game_.runDelayed()
		expect.equal(#game_.statesFor(player), before + 1)
		expect.equal(game_.state(player).data.marker, "m50")

		-- Once the interval has passed, a change goes out at once.
		shared.time += 0.1
		game_.runtime.update(player, setMarker("late"))
		expect.equal(game_.state(player).data.marker, "late")
		expect.equal(#game_.delayed, 0)

		-- An explicit request is never delayed, even inside the interval.
		game_.runtime.update(player, setMarker("requested"))
		game_.client(player, "RequestSync")
		expect.equal(game_.state(player).data.marker, "requested")
		local count = #game_.statesFor(player)
		game_.runDelayed() -- the grouped send it replaced sends nothing more
		expect.equal(#game_.statesFor(player), count)
	end)

	t.test("a grouped send never reaches a player who left", function()
		local game_ = setup()
		game_.manualDelay = true
		local player = game_.players.add(11)
		waitStatus(game_, player, "ready")
		game_.runDelayed()
		game_.runtime.update(player, setMarker("pending"))
		expect.equal(#game_.delayed, 1)
		local before = #game_.sent
		game_.players.remove(player)
		game_.runDelayed()
		expect.equal(#game_.sent, before)
	end)
end

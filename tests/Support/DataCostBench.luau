--[[
	Measures the cost of the player data (Phase 6, step 1): 30 players making
	30 stats changes per second each, with a fake collection of N pets in its
	own section, the old way (everything copied and checked, the whole data
	sent) and the new way (only `stats`, only the changed sections sent).
	Not a test: run it from the Command Bar or the Studio tools, in Edit:

	  require(game.ServerStorage.UnitTest.Support.DataCostBench)({ 0, 100, 500 })
	  ... ({ 500 }, { "new" })   one way only (the old one is slow with many pets)

	Returns, per pet count and way: CPU milliseconds per second of play (all
	players) and KB per second sent to each player (10 sends per second, the
	replication interval).
]]

return function(petCounts: { number }, ways: { string }?): { any }
	local HttpService = game:GetService("HttpService")
	local PlayerData = game:GetService("ServerScriptService").Server.platform.PlayerData
	local PlayerSessions = require(PlayerData.PlayerSessions)
	local SessionStore = require(PlayerData.SessionStore)
	local Schema = require(PlayerData.Schema)
	local StateDelta = require(game:GetService("ReplicatedStorage").Shared.net.StateDelta)
	local FakeStore = require(script.Parent.FakeStore)

	local PLAYERS, CHANGES, SENDS = 30, 30, 10

	local function newSessions(pets: number)
		local time = 1000
		local fake = FakeStore()
		local store = SessionStore.new({
			update = fake.update,
			now = function()
				return time
			end,
			schema = Schema,
			lockTimeout = 300,
		})
		local ids = 0
		local sessions = PlayerSessions.new({
			store = store,
			validate = Schema.validate,
			config = {
				loadDelays = { 2 },
				releaseDelays = { 1 },
				jitter = 0,
				retryCooldown = 30,
				autosaveInterval = 1e9,
				pausedSaveInterval = 15,
				leaseTimeout = 1e8,
			},
			clock = function()
				return time
			end,
			sleep = function()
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
				return "bench-" .. ids
			end,
			keyFor = function(userId)
				return "player_" .. userId
			end,
			onChanged = function() end,
			onLoaded = function(draft)
				local list = {}
				for index = 1, pets do
					list[index] = { id = `pet{index}`, kind = "dog", level = index % 50, shiny = index % 7 == 0, power = "1.5e12" }
				end
				draft.pets = { list = list, equipped = { 1, 2, 3 } }
			end,
			log = function() end,
		})
		for userId = 1, PLAYERS do
			sessions.open(userId)
		end
		for _ = 1, 200 do
			local ready = true
			for userId = 1, PLAYERS do
				local view = sessions.view(userId)
				if not view or view.status ~= "ready" then
					ready = false
				end
			end
			if ready then
				break
			end
			task.wait()
		end
		return sessions
	end

	local function measure(pets: number, newWay: boolean)
		local sessions = newSessions(pets)
		local sections = if newWay then { "stats" } else nil
		local encoders = {}
		for userId = 1, PLAYERS do
			encoders[userId] = StateDelta.encoder()
			encoders[userId].encode(sessions.view(userId) :: any, true) -- the first, whole message
		end
		local bytes = 0
		local started = os.clock()
		for step = 1, CHANGES do
			for userId = 1, PLAYERS do
				sessions.update(userId, function(draft)
					draft.stats.rebirths += 1
				end, sections)
				if step % (CHANGES / SENDS) == 0 then
					local view = sessions.view(userId) :: any
					local payload = if newWay then encoders[userId].encode(view, false) else view
					bytes += #HttpService:JSONEncode(payload)
				end
			end
		end
		local cpu = (os.clock() - started) * 1000
		for userId = 1, PLAYERS do
			sessions.close(userId)
		end
		return {
			pets = pets,
			way = if newWay then "new" else "old",
			cpuMsPerSecond = math.round(cpu * 10) / 10,
			kbPerSecondPerPlayer = math.round(bytes / PLAYERS / 1024 * 10) / 10,
		}
	end

	local results = {}
	for _, pets in petCounts do
		for _, way in ways or { "old", "new" } do
			table.insert(results, measure(pets, way == "new"))
			task.wait()
		end
		task.wait()
	end
	return results
end

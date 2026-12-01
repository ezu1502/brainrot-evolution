--!strict
--[[
	Public API of the player data on the server, and its Roblox wiring.

	  get(player)              read-only data, or nil unless it may change
	  update(player, mutator)  the only way to change progress

	There is no fallback storage. If the DataStore is unavailable (including
	Studio without API access) players stay blocked.
]]

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local Config = require(script.Parent.Config)
local Net = require(script.Parent.Parent.Net)
local PlayerSessions = require(script.Parent.PlayerSessions)
local Schema = require(script.Parent.Schema)
local SessionStore = require(script.Parent.SessionStore)

-- Changing the name starts every player over: use Schema migrations instead.
local STORE_NAME = "PlayerData"

local PlayerDataService = {}

local dataStore: DataStore? = nil

local function updateRecord(key: string, transform: (old: any) -> (any, { number }?))
	-- Fetched lazily: GetDataStore itself raises in an unpublished place.
	local store = dataStore or DataStoreService:GetDataStore(STORE_NAME)
	dataStore = store
	local produced = false
	local written = store:UpdateAsync(key, function(old: any)
		local record, userIds = transform(old)
		produced = record ~= nil
		return record, userIds
	end)
	-- A successful write returns the new value. Without it, do not treat the
	-- write as confirmed.
	if produced and written == nil then
		error("UpdateAsync did not return the written value")
	end
end

local sessions: any

local function sendState(player: Player)
	local view = sessions.view(player.UserId)
	if view then
		Net.send("PlayerState", player, view)
	end
end

function PlayerDataService.init()
	local problem = Config.validate(Config)
	assert(problem == nil, `PlayerData config: {problem}`)

	sessions = PlayerSessions.new({
		store = SessionStore.new({
			update = updateRecord,
			now = os.time,
			schema = Schema,
			lockTimeout = Config.lockTimeout,
		}),
		validate = Schema.validate,
		config = Config.sessions,
		clock = os.clock, -- elapsed time, unaffected by clock adjustments
		sleep = function(seconds)
			task.wait(seconds)
		end,
		spawn = function(callback)
			task.spawn(callback)
		end,
		random = math.random,
		newSessionId = function()
			return HttpService:GenerateGUID(false)
		end,
		keyFor = function(userId)
			return `player_{userId}`
		end,
		onChanged = function(userId)
			local player = Players:GetPlayerByUserId(userId)
			if player then
				sendState(player)
			end
		end,
		onLoaded = function(draft)
			draft.meta.sessionCount += 1
		end,
		log = function(message)
			warn(`[PlayerData] {message}`)
		end,
	})

	Net.on("RequestSync", sendState)
	Net.on("RetryLoad", function(player)
		if not sessions.retry(player.UserId) then
			-- Refused: make sure the client shows the real state.
			sendState(player)
		end
	end)
end

function PlayerDataService.start()
	local function onPlayerAdded(player: Player)
		task.spawn(sessions.open, player.UserId)
	end

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		sessions.close(player.UserId)
	end)

	game:BindToClose(function()
		sessions.closeAll()
	end)

	task.spawn(function()
		while true do
			task.wait(Config.tickSeconds)
			-- This loop drives every retry: an error must not end it.
			local ok, message = pcall(sessions.tick)
			if not ok then
				warn(`[PlayerData] tick failed: {message}`)
			end
		end
	end)
end

function PlayerDataService.get(player: Player): any
	return sessions.get(player.UserId)
end

function PlayerDataService.update(player: Player, mutator: (draft: any) -> ()): boolean
	return sessions.update(player.UserId, mutator)
end

return table.freeze(PlayerDataService)

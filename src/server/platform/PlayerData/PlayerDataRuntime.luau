--!strict
--[[
	The player data service, with everything external injected so the whole
	path (join, load, change, save, leave, shutdown) can run against an
	in-memory store. PlayerDataService supplies the real Roblox services.

	This module must not reference DataStoreService.
]]

local Config = require(script.Parent.Config)
local PlayerSessions = require(script.Parent.PlayerSessions)
local Schema = require(script.Parent.Schema)
local SessionStore = require(script.Parent.SessionStore)
local StateSender = require(script.Parent.StateSender)

-- Changing the name starts every player over: use Schema migrations instead.
local STORE_NAME = "PlayerData"

export type Environment = {
	read players: Players,
	read net: {
		read on: (name: string, handler: (player: Player, ...any) -> ()) -> (),
		read send: (name: string, player: Player, payload: unknown) -> (),
	},
	-- Returns an object with GlobalDataStore's UpdateAsync. May raise.
	read getDataStore: (name: string) -> any,
	read bindToClose: (callback: () -> ()) -> (),
	read newSessionId: () -> string,
	read now: () -> number, -- Unix time, comparable between servers
	read clock: () -> number, -- elapsed seconds, never jumps
	read sleep: (seconds: number) -> (),
	read spawn: (callback: () -> ()) -> (),
	-- Runs callback once, about `seconds` later, without yielding the caller.
	read delay: (seconds: number, callback: () -> ()) -> (),
	-- Calls callback repeatedly, waiting `seconds` between calls.
	read every: (seconds: number, callback: () -> ()) -> (),
	read random: () -> number, -- [0, 1)
	read log: (message: string) -> (),
}

local PlayerDataRuntime = {}

function PlayerDataRuntime.new(environment: Environment)
	local players = environment.players
	local dataStore: any = nil

	local function updateRecord(key: string, transform: (old: any) -> (any, { number }?))
		-- Fetched lazily: GetDataStore itself raises in an unpublished place.
		local store = dataStore or environment.getDataStore(STORE_NAME)
		dataStore = store

		local produced = false
		local written = store:UpdateAsync(key, function(old: any)
			local record, userIds = transform(old)
			produced = record ~= nil
			return record, userIds
		end)
		-- A successful write returns the new value. Without it, do not treat
		-- the write as confirmed.
		if produced and written == nil then
			error("UpdateAsync did not return the written value")
		end
	end

	-- Assigned below: sessions reports changes through it and it reads sessions.
	local stateSender: any

	local sessions = PlayerSessions.new({
		store = SessionStore.new({
			update = updateRecord,
			now = environment.now,
			schema = Schema,
			lockTimeout = Config.lockTimeout,
		}),
		validate = Schema.validate,
		config = Config.sessions,
		clock = environment.clock,
		sleep = environment.sleep,
		spawn = environment.spawn,
		random = environment.random,
		newSessionId = environment.newSessionId,
		keyFor = function(userId: number): string
			return `player_{userId}`
		end,
		onChanged = function(userId: number)
			local player = players:GetPlayerByUserId(userId)
			if player then
				stateSender.changed(player)
			end
		end,
		onLoaded = function(draft: any)
			draft.meta.sessionCount += 1
		end,
		log = environment.log,
	})

	-- Paces the PlayerState remote: status changes and explicit requests go out
	-- at once, data-only changes are grouped (see StateSender).
	stateSender = StateSender.new({
		clock = environment.clock,
		delay = environment.delay,
		interval = Config.replicationInterval,
		viewOf = function(player: Player): any
			return sessions.view(player.UserId)
		end,
		send = function(player: Player, view: any)
			environment.net.send("PlayerState", player, view)
		end,
	})

	local runtime = {}

	function runtime.init()
		local problem = Config.validate(Config)
		assert(problem == nil, `PlayerData config: {problem}`)

		environment.net.on("RequestSync", function(player: Player)
			stateSender.sync(player)
		end)
		environment.net.on("RetryLoad", function(player: Player)
			if not sessions.retry(player.UserId) then
				-- Refused: make sure the client shows the real state.
				stateSender.sync(player)
			end
		end)
	end

	function runtime.start()
		local function onPlayerAdded(player: Player)
			local userId = player.UserId
			environment.spawn(function()
				sessions.open(userId)
			end)
		end

		players.PlayerAdded:Connect(onPlayerAdded)
		for _, player in players:GetPlayers() do
			onPlayerAdded(player)
		end
		players.PlayerRemoving:Connect(function(player: Player)
			-- First: nothing scheduled may reach a player who is gone.
			stateSender.forget(player)
			sessions.close(player.UserId)
		end)

		environment.bindToClose(function()
			sessions.closeAll()
		end)

		environment.every(Config.tickSeconds, function()
			-- This drives every retry: an error must not end the loop.
			local ok, message = pcall(sessions.tick)
			if not ok then
				environment.log(`tick failed: {message}`)
			end
		end)
	end

	-- Read-only data, or nil unless it may change.
	function runtime.get(player: Player): any
		return sessions.get(player.UserId)
	end

	-- The only way to change progress.
	function runtime.update(player: Player, mutator: (draft: any) -> ()): boolean
		return sessions.update(player.UserId, mutator)
	end

	-- Test tools only: nothing of this player's session is saved from now on.
	function runtime.freeze(player: Player): boolean
		return sessions.freeze(player.UserId)
	end

	function runtime.isFrozen(player: Player): boolean
		return sessions.isFrozen(player.UserId)
	end

	return table.freeze(runtime)
end

return table.freeze(PlayerDataRuntime)

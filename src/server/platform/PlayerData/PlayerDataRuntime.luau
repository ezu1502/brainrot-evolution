--!strict
--[[
	The player data service, with everything external injected so the whole
	path (join, load, change, save, leave, shutdown) can run against an
	in-memory store. PlayerDataService supplies the real Roblox services.

	This module must not reference DataStoreService.

	The client gets its state through StateDelta (Phase 6): the first message
	and every requested sync carry the whole data; the others only the
	sections that changed. The server's data stays the only truth.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StateDelta = require(ReplicatedStorage.Shared.net.StateDelta)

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

	-- One encoder per player; `fullNext` makes their next message whole.
	local encoders: { [Player]: StateDelta.Encoder } = {}
	local fullNext: { [Player]: boolean } = {}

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
			local encoder = encoders[player]
			if encoder == nil then
				encoder = StateDelta.encoder()
				encoders[player] = encoder
			end
			local full = fullNext[player] == true
			fullNext[player] = nil
			environment.net.send("PlayerState", player, encoder.encode(view, full))
		end,
	})

	local runtime = {}

	-- Called while a leaving player's data may still change, just before it
	-- is saved for the last time (Phase 10.5: what a feature keeps in memory,
	-- like the quest counts, is written in time).
	local closingListeners: { (player: Player) -> () } = {}
	local function beforeClose(player: Player)
		for _, listener in closingListeners do
			local ok, message = pcall(listener, player)
			if not ok then
				environment.log(`beforeClose failed for {player.Name}: {message}`)
			end
		end
	end

	function runtime.beforeClose(callback: (player: Player) -> ())
		table.insert(closingListeners, callback)
	end

	function runtime.init()
		local problem = Config.validate(Config)
		assert(problem == nil, `PlayerData config: {problem}`)

		-- A sync is always the whole state: the client may have missed or
		-- doubted something, and this puts it back on the server's copy.
		local function syncWhole(player: Player)
			fullNext[player] = true
			stateSender.sync(player)
		end
		environment.net.on("RequestSync", syncWhole)
		environment.net.on("RetryLoad", function(player: Player)
			if not sessions.retry(player.UserId) then
				-- Refused: make sure the client shows the real state.
				syncWhole(player)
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
			encoders[player] = nil
			fullNext[player] = nil
			beforeClose(player)
			sessions.close(player.UserId)
		end)

		environment.bindToClose(function()
			for _, player in players:GetPlayers() do
				beforeClose(player)
			end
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

	-- The only way to change progress. `sections` (e.g. { "stats" }): only
	-- those may change, and only they are copied and checked (see
	-- PlayerSessions); without it, everything.
	function runtime.update(player: Player, mutator: (draft: any) -> (), sections: { string }?): boolean
		return sessions.update(player.UserId, mutator, sections)
	end

	-- Test tools only: nothing of this player's session is saved from now on.
	-- Saves now; true once everything changed so far is stored (purchases).
	-- Yields.
	function runtime.commit(player: Player): boolean
		return sessions.commit(player.UserId)
	end

	function runtime.freeze(player: Player): boolean
		return sessions.freeze(player.UserId)
	end

	function runtime.isFrozen(player: Player): boolean
		return sessions.isFrozen(player.UserId)
	end

	return table.freeze(runtime)
end

return table.freeze(PlayerDataRuntime)

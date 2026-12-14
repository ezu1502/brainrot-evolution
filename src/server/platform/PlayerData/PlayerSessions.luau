--!strict
--[[
	Lifecycle of each player's data on this server.

	  loading -> ready <-> paused
	     |         |         |
	     +------> failed <---+        failed -> loading only on retry()

	Progress can change only through update(), and only while "ready". There is
	no temporary or fallback profile: without a successful load there is no
	data at all.

	  loading  bounded automatic attempts are running
	  paused   no save confirmed for leaseTimeout; data is kept and saving is
	           tried every pausedSaveInterval, with no limit while the player
	           stays, because giving up would lose progress
	  failed   no data in memory; waits for the player to retry or leave

	Leaving "paused" takes a confirmed save that is both recent (it started
	less than leaseTimeout ago) and complete (it wrote exactly the data now in
	memory). A request that errors never counts, even if it was applied.

	Every store request of a player is serialized. Time and scheduling are
	injected so that failure scenarios can be tested.

	update(userId, mutator, sections?): with `sections` (e.g. { "stats" }),
	only those sections are copied, given to the mutator and checked; every
	other section is the stored (frozen) table itself, so writing to it fails
	and the whole update is refused, and replacing or removing it is refused
	too. Without `sections`, everything is copied and checked (the safe
	default, for rare changes). Either way it is all or nothing.

	freeze(userId): for test tools only. From then on the saves of that
	player still refresh the lock (so the session stays "ready"), but never
	write data: the stored record stays as it was before, and everything
	that happens afterwards in this session is dropped when they leave.
]]

local SessionStore = require(script.Parent.SessionStore)

-- Only read here, so frozen tables are accepted.
export type Config = {
	read loadDelays: { number }, -- waits between load attempts: attempts = #delays + 1
	read releaseDelays: { number }, -- same, for the final save
	read jitter: number, -- each wait is stretched by up to this fraction
	read retryCooldown: number, -- minimum time before a manual retry
	read autosaveInterval: number,
	read pausedSaveInterval: number,
	read leaseTimeout: number, -- must be shorter than the store's lock timeout
}

export type Dependencies = {
	store: SessionStore.SessionStore,
	-- Checks the whole data, or only the sections listed.
	validate: (data: unknown, only: { string }?) -> string?,
	config: Config,
	clock: () -> number, -- monotonic seconds
	sleep: (seconds: number) -> (),
	spawn: (callback: () -> ()) -> (),
	random: () -> number, -- [0, 1]
	newSessionId: () -> string,
	keyFor: (userId: number) -> string,
	onChanged: (userId: number) -> (),
	onLoaded: (draft: any) -> (), -- mutator applied after each load
	log: (message: string) -> (),
}

export type Status = "loading" | "ready" | "paused" | "failed"

export type View = {
	status: Status,
	reason: string?,
	retryIn: number?,
	data: any,
}

type Record = {
	userId: number,
	key: string,
	sessionId: string,
	status: Status,
	reason: string?,
	data: any, -- frozen; nil unless loaded
	retryAt: number,
	confirmedAt: number, -- start of the last successful write
	attemptedAt: number,
	busy: boolean, -- a store request is in progress
	closing: boolean,
	updating: boolean,
	ambiguous: boolean, -- a failed load may have left our lock behind
	frozen: boolean, -- saves keep the lock but never write data (test tools)
}

local BUSY_POLL = 0.1

local PlayerSessions = {}

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, child in value do
		copy[key] = deepCopy(child)
	end
	return copy
end

local function deepFreeze(value: any): any
	if type(value) == "table" and not table.isfrozen(value) then
		for _, child in value do
			deepFreeze(child)
		end
		table.freeze(value)
	end
	return value
end

function PlayerSessions.new(dependencies: Dependencies)
	local config = dependencies.config
	local store = dependencies.store
	local clock = dependencies.clock
	local sleep = dependencies.sleep
	local log = dependencies.log

	local records: { [number]: Record } = {}
	local pending: { [number]: {} } = {} -- opens waiting for a previous record
	local shuttingDown = false

	local sessions = {}

	local function notify(record: Record)
		if records[record.userId] == record and not record.closing then
			local ok, message = pcall(dependencies.onChanged, record.userId)
			if not ok then
				log(`onChanged failed for {record.userId}: {message}`)
			end
		end
	end

	local function setStatus(record: Record, status: Status, reason: string?)
		record.status = status
		record.reason = reason
		notify(record)
	end

	local function fail(record: Record, reason: string)
		record.data = nil
		record.retryAt = clock() + config.retryCooldown
		setStatus(record, "failed", reason)
	end

	local function leaseValid(record: Record): boolean
		return clock() - record.confirmedAt < config.leaseTimeout
	end

	local function pause(record: Record)
		log(`no confirmed save for {record.userId}; progress paused`)
		setStatus(record, "paused", "unsaved")
	end

	local function checkLease(record: Record)
		if record.status == "ready" and not leaseValid(record) then
			pause(record)
		end
	end

	local function withLock(record: Record, callback: () -> ())
		while record.busy do
			sleep(BUSY_POLL)
		end
		record.busy = true
		local ok, message = pcall(callback)
		record.busy = false
		if not ok then
			error(message, 0)
		end
	end

	local function waitFor(delay: number)
		sleep(delay * (1 + dependencies.random() * config.jitter))
	end

	local function runMutator(record: Record, mutator: (draft: any) -> (), draft: any)
		record.updating = true
		local thread = coroutine.create(mutator)
		local ok, message = coroutine.resume(thread, draft)
		record.updating = false

		if not ok then
			error(`mutator failed: {message}`, 0)
		end
		if coroutine.status(thread) ~= "dead" then
			task.cancel(thread)
			error("mutator must not yield", 0)
		end
	end

	-- Applies mutator to a copy and swaps it in only if everything succeeds.
	local function apply(record: Record, mutator: (draft: any) -> (), sections: { string }?)
		if record.updating then
			error("update must not be called from inside a mutator", 0)
		end
		if sections == nil then
			local draft = deepCopy(record.data)
			runMutator(record, mutator, draft)
			local problem = dependencies.validate(draft)
			if problem then
				error(`mutator produced invalid data: {problem}`, 0)
			end
			-- Copied again so no outside reference can reach the stored table.
			record.data = deepFreeze(deepCopy(draft))
			return
		end

		-- Only the declared sections are copied; the others stay the stored,
		-- frozen tables (a write to them raises inside the mutator).
		local current = record.data
		local allowed: { [string]: boolean } = {}
		for _, name in sections do
			if type(name) ~= "string" then
				error("update: sections must be texts", 0)
			end
			allowed[name] = true
		end
		local draft = table.clone(current)
		for name in allowed do
			if current[name] ~= nil then
				draft[name] = deepCopy(current[name])
			end
		end
		runMutator(record, mutator, draft)

		-- Nothing outside the declared sections may be replaced or removed.
		for key, value in draft do
			if not allowed[key] and not rawequal(value, current[key]) then
				error(`mutator changed section {tostring(key)}, which it did not declare`, 0)
			end
		end
		for key in current do
			if not allowed[key] and draft[key] == nil then
				error(`mutator removed section {tostring(key)}, which it did not declare`, 0)
			end
		end
		local problem = dependencies.validate(draft, sections)
		if problem then
			error(`mutator produced invalid data: {problem}`, 0)
		end

		-- A new top level: the declared sections copied again (so no outside
		-- reference reaches them) and frozen; the others shared as they were.
		local stored = {}
		for key, value in draft do
			stored[key] = if allowed[key] then deepFreeze(deepCopy(value)) else value
		end
		record.data = table.freeze(stored)
	end

	local function loadRound(record: Record)
		setStatus(record, "loading", nil)
		local attempts = #config.loadDelays + 1
		local reason = "unavailable"

		for attempt = 1, attempts do
			local result: SessionStore.Result? = nil
			withLock(record, function()
				if record.closing then
					return
				end
				local startedAt = clock()
				local response = store.acquire(record.key, record.userId, record.sessionId)
				result = response
				if response.ok then
					-- Stored inside the lock so close() always sees it.
					record.data = deepFreeze(response.data)
					record.confirmedAt = startedAt
					record.attemptedAt = startedAt
				elseif response.reason == "unavailable" then
					record.ambiguous = true
				end
			end)

			if record.closing or not result then
				return
			end

			if result.ok then
				-- Everything copied and checked (no sections): it runs once per load.
				local applied, message = pcall(apply, record, dependencies.onLoaded, nil)
				if not applied then
					log(`onLoaded failed for {record.userId}: {message}`)
				end
				-- A very slow load must not open with an expired lease.
				if leaseValid(record) then
					setStatus(record, "ready", nil)
				else
					pause(record)
				end
				return
			end

			reason = result.reason or "unavailable"
			log(`load {attempt}/{attempts} for {record.userId} failed: {reason} {result.detail or ""}`)

			-- Retrying cannot repair a record this server does not accept.
			if reason ~= "unavailable" and reason ~= "locked" then
				break
			end
			if attempt < attempts then
				waitFor(config.loadDelays[attempt])
				if record.closing then
					return
				end
			end
		end

		fail(record, reason)
	end

	-- Loads a player's data. Yields until ready or failed.
	function sessions.open(userId: number)
		if shuttingDown then
			return
		end
		local token = {}
		pending[userId] = token

		-- A quick rejoin must wait for the previous final save.
		while records[userId] do
			if not records[userId].closing then
				pending[userId] = nil
				return
			end
			sleep(BUSY_POLL)
			if pending[userId] ~= token then
				return
			end
		end
		pending[userId] = nil
		if shuttingDown then
			return
		end

		local record: Record = {
			userId = userId,
			key = dependencies.keyFor(userId),
			sessionId = dependencies.newSessionId(),
			status = "loading",
			reason = nil,
			data = nil,
			retryAt = 0,
			confirmedAt = 0,
			attemptedAt = 0,
			busy = false,
			closing = false,
			updating = false,
			ambiguous = false,
			frozen = false,
		}
		records[userId] = record
		loadRound(record)
	end

	-- A new round of attempts, only from "failed" and after the cooldown.
	-- Returns false when refused; otherwise yields like open().
	function sessions.retry(userId: number): boolean
		local record = records[userId]
		if shuttingDown or not record or record.closing then
			return false
		end
		if record.status ~= "failed" or clock() < record.retryAt then
			return false
		end
		loadRound(record)
		return true
	end

	function sessions.view(userId: number): View?
		local record = records[userId]
		if not record or record.closing then
			return nil
		end
		checkLease(record)
		return {
			status = record.status,
			reason = record.reason,
			retryIn = if record.status == "failed" then math.max(0, record.retryAt - clock()) else nil,
			data = record.data,
		}
	end

	-- Read-only data, available only while progress may change.
	function sessions.get(userId: number): any
		local record = records[userId]
		if not record or record.closing then
			return nil
		end
		checkLease(record)
		return if record.status == "ready" then record.data else nil
	end

	-- The only way to change progress. All or nothing: returns false without
	-- running mutator unless ready; raises, changing nothing, if mutator
	-- errors, yields, produces invalid data or touches a section it did not
	-- declare (when `sections` is given).
	function sessions.update(userId: number, mutator: (draft: any) -> (), sections: { string }?): boolean
		local record = records[userId]
		if not record or record.closing then
			return false
		end
		checkLease(record)
		if record.status ~= "ready" then
			return false
		end
		apply(record, mutator, sections)
		notify(record)
		return true
	end

	-- One save of the record (the lock already held). Returns whether the
	-- store confirmed the data as it was when the save began.
	local function saveLocked(record: Record): boolean
		if record.closing or record.data == nil then
			return false
		end
		do
			local startedAt = clock()
			record.attemptedAt = startedAt
			-- update() may swap record.data while the request is in progress.
			local snapshot = record.data
			-- Frozen: only the lock is refreshed; the stored data stays as is.
			local result = store.save(record.key, record.userId, record.sessionId, if record.frozen then nil else snapshot)

			if result.ok then
				record.confirmedAt = startedAt
				if record.status ~= "paused" then
					checkLease(record)
				elseif record.data == snapshot and leaseValid(record) then
					setStatus(record, "ready", nil)
				end
				-- Otherwise it stays paused until the next save confirms all.
			elseif result.reason == "unavailable" then
				log(`save for {record.userId} failed: {result.detail or ""}`)
				checkLease(record)
			else
				-- This server may not write anymore: its copy is discarded.
				log(`save for {record.userId} refused: {result.reason} {result.detail or ""}`)
				fail(record, result.reason or "lost")
			end
			return result.ok == true
		end
	end

	function sessions.save(userId: number)
		local record = records[userId]
		if not record then
			return
		end
		withLock(record, function()
			saveLocked(record)
		end)
	end

	-- Saves now and says whether everything changed so far is stored (Phase
	-- 9: a purchase is confirmed to Roblox only after this). Yields. A frozen
	-- session (test tools) writes nothing and answers true.
	function sessions.commit(userId: number): boolean
		local record = records[userId]
		if not record or record.closing or record.data == nil then
			return false
		end
		if record.frozen then
			return true
		end
		local ok = false
		withLock(record, function()
			ok = saveLocked(record)
		end)
		return ok
	end

	-- Test tools only: nothing of this session is written from now on (see
	-- the top of this file). Returns whether there was a session to freeze.
	function sessions.freeze(userId: number): boolean
		local record = records[userId]
		if not record or record.closing then
			return false
		end
		record.frozen = true
		return true
	end

	function sessions.isFrozen(userId: number): boolean
		local record = records[userId]
		return record ~= nil and record.frozen
	end

	-- Call every few seconds: enforces leases and runs due saves.
	function sessions.tick()
		for userId, record in records do
			if record.closing or record.data == nil then
				continue
			end
			checkLease(record)
			local interval = if record.status == "paused"
				then config.pausedSaveInterval
				else config.autosaveInterval
			if not record.busy and clock() - record.attemptedAt >= interval then
				record.attemptedAt = clock()
				dependencies.spawn(function()
					sessions.save(userId)
				end)
			end
		end
	end

	-- Final request(s) of a record: save and unlock, or only unlock.
	local function release(record: Record)
		local hasData = record.data ~= nil
		if not hasData and not record.ambiguous then
			return
		end
		local attempts = #config.releaseDelays + 1
		for attempt = 1, attempts do
			local result = store.release(record.key, record.userId, record.sessionId, if record.frozen then nil else record.data)
			if result.ok then
				return
			end
			if result.reason ~= "unavailable" then
				if hasData then
					log(`final save for {record.userId} not confirmed: {result.reason} {result.detail or ""}`)
				end
				return
			end
			if attempt < attempts then
				waitFor(config.releaseDelays[attempt])
			end
		end
		log(`final request for {record.userId} gave up after {attempts} attempts`
			.. (if hasData then "; changes since the last save may be lost" else ""))
	end

	-- Saves, unlocks and forgets a player. Yields until done.
	function sessions.close(userId: number)
		pending[userId] = nil
		local record = records[userId]
		if not record then
			return
		end
		if record.closing then
			while records[userId] == record do
				sleep(BUSY_POLL)
			end
			return
		end
		record.closing = true

		local ok, message = pcall(withLock, record, function()
			release(record)
		end)
		if not ok then
			log(`close failed for {userId}: {message}`)
		end
		records[userId] = nil
	end

	-- For server shutdown. Closes everyone in parallel and refuses new loads.
	function sessions.closeAll()
		shuttingDown = true
		table.clear(pending)
		local userIds = {}
		for userId in records do
			table.insert(userIds, userId)
		end
		for _, userId in userIds do
			dependencies.spawn(function()
				sessions.close(userId)
			end)
		end
		while next(records) do
			sleep(BUSY_POLL)
		end
	end

	return table.freeze(sessions)
end

return table.freeze(PlayerSessions)

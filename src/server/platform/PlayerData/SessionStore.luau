--!strict
--[[
	Session-locked persistence of one record per player.

	The lock lives in the same record as the data, so checking ownership and
	writing happen atomically inside a single UpdateAsync:

	  { format, schemaVersion, data, session = { id, updatedAt }? }

	Integrity rules:
	  * a default profile is created only when a successful read finds nothing;
	  * anything unrecognized (corrupt, newer version, failed migration) is
	    left untouched;
	  * only the session holding the lock may write.

	This module never retries or waits. A failed request may still have been
	applied by the backend, so retries must reuse the same sessionId: that is
	how a session recognizes its own lock.
]]

local FORMAT = "BrainrotProfile"

export type Schema = {
	read VERSION: number,
	read migrations: { [number]: (data: any) -> any },
	read default: (now: number) -> any,
	read validate: (data: unknown, only: { string }?) -> string?,
}

export type Dependencies = {
	-- Same contract as GlobalDataStore:UpdateAsync: may run transform more
	-- than once, writes nothing if it returns nil, and raises on failure.
	update: (key: string, transform: (old: any) -> (any, { number }?)) -> (),
	-- Unix time in seconds, comparable between servers.
	now: () -> number,
	schema: Schema,
	-- A lock not refreshed for this long belongs to a dead server.
	lockTimeout: number,
}

--[[
	reason:
	  "unavailable"  the request failed; the write may or may not have happened
	  "locked"       another session holds the record          (load only)
	  "corrupt"      the stored record is not recognized
	  "newer"        saved by a newer version of the game
	  "migration"    migrating the stored data failed          (load only)
	  "lost"         this session no longer owns the record    (write only)
	  "invalid"      the data to write fails validation        (write only)
]]
export type Result = {
	ok: boolean,
	reason: string?,
	detail: string?,
	data: any,
}

local SessionStore = {}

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

local function failure(reason: string, detail: string?): Result
	return { ok = false, reason = reason, detail = detail, data = nil }
end

local function success(data: any): Result
	return { ok = true, reason = nil, detail = nil, data = data }
end

local function isEnvelope(record: any): boolean
	if type(record) ~= "table" or record.format ~= FORMAT then
		return false
	end
	local version = record.schemaVersion
	if type(version) ~= "number" or version % 1 ~= 0 or version < 1 then
		return false
	end
	if type(record.data) ~= "table" then
		return false
	end
	local session = record.session
	if session ~= nil then
		if type(session) ~= "table" or type(session.id) ~= "string" or type(session.updatedAt) ~= "number" then
			return false
		end
	end
	return true
end

function SessionStore.new(dependencies: Dependencies)
	local schema = dependencies.schema

	-- Runs one atomic update. decide returns the outcome and, only when
	-- something must be written, the new record.
	local function transact(key: string, userId: number, decide: (old: any) -> (Result, any)): Result
		local outcome: Result? = nil

		local ok, message = pcall(dependencies.update, key, function(old: any): (any, { number }?)
			-- A bug here must never turn into a write.
			local decided, result, record = pcall(decide, old)
			if not decided then
				outcome = failure("corrupt", tostring(result))
				return nil
			end
			outcome = result
			if record == nil then
				return nil
			end
			return record, { userId }
		end)

		if not ok then
			return failure("unavailable", tostring(message))
		end
		if outcome == nil then
			return failure("unavailable", "the store did not run the update")
		end
		return outcome
	end

	local store = {}

	-- Takes the lock and returns the data, migrated to the current version.
	function store.acquire(key: string, userId: number, sessionId: string): Result
		return transact(key, userId, function(old: any): (Result, any)
			local now = dependencies.now()
			local data

			if old == nil then
				data = schema.default(now)
			else
				if not isEnvelope(old) then
					return failure("corrupt", "unrecognized record"), nil
				end
				if old.schemaVersion > schema.VERSION then
					return failure("newer", `stored version {old.schemaVersion}`), nil
				end

				local session = old.session
				if session and session.id ~= sessionId and now - session.updatedAt < dependencies.lockTimeout then
					return failure("locked"), nil
				end

				data = deepCopy(old.data)
				for from = old.schemaVersion, schema.VERSION - 1 do
					local migration = schema.migrations[from]
					if not migration then
						return failure("migration", `no migration from version {from}`), nil
					end
					local migrated, result = pcall(migration, data)
					if not migrated then
						return failure("migration", tostring(result)), nil
					end
					data = result
				end
			end

			local problem = schema.validate(data)
			if problem then
				return failure("corrupt", problem), nil
			end

			return success(data), {
				format = FORMAT,
				schemaVersion = schema.VERSION,
				data = deepCopy(data),
				session = { id = sessionId, updatedAt = now },
			}
		end)
	end

	-- Shared by save and release. data = nil keeps the stored data.
	local function write(key: string, userId: number, sessionId: string, data: any, release: boolean): Result
		if data ~= nil then
			local problem = schema.validate(data)
			if problem then
				return failure("invalid", problem)
			end
		end

		return transact(key, userId, function(old: any): (Result, any)
			-- A missing record is never recreated here.
			if old == nil then
				return failure("lost", "record no longer exists"), nil
			end
			if not isEnvelope(old) then
				return failure("corrupt", "unrecognized record"), nil
			end
			if old.schemaVersion > schema.VERSION then
				return failure("newer", `stored version {old.schemaVersion}`), nil
			end
			if not old.session or old.session.id ~= sessionId then
				return failure("lost"), nil
			end

			-- Without new data the stored data and version stay as they are.
			local record = deepCopy(old)
			if data ~= nil then
				record.schemaVersion = schema.VERSION
				record.data = deepCopy(data)
			end
			record.session = if release then nil else { id = sessionId, updatedAt = dependencies.now() }
			return success(nil), record
		end)
	end

	-- Writes the data and refreshes the lock.
	function store.save(key: string, userId: number, sessionId: string, data: any): Result
		return write(key, userId, sessionId, data, false)
	end

	-- Frees the lock, writing data first when given.
	function store.release(key: string, userId: number, sessionId: string, data: any?): Result
		return write(key, userId, sessionId, data, true)
	end

	return table.freeze(store)
end

export type SessionStore = typeof(SessionStore.new((nil :: any) :: Dependencies))

return table.freeze(SessionStore)

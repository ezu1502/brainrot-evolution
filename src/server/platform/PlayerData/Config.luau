--!strict
--[[
	Every timing of the player data system. The server refuses to start if the
	values break the relations checked by validate().

	lockTimeout: how long an unrefreshed session lock is respected.
	  Known limitation: after a server crashes, its player stays blocked for up
	  to this long. A longer value is safer against two sessions at once; a
	  shorter one means less waiting.
	  Changing it: raising it is safe. Before lowering it, remember that old
	  servers keep running with the old values during an update, so the new
	  lockTimeout must stay at least LEASE_MARGIN above the leaseTimeout of
	  every version still running.
]]

local PlayerSessions = require(script.Parent.PlayerSessions)

-- A server must stop accepting progress this long before its lock may be taken.
local LEASE_MARGIN = 60
-- Roblox gives BindToClose 30 s; the final save waits must fit well inside.
local SHUTDOWN_WAIT_LIMIT = 25

local sessions: PlayerSessions.Config = {
	loadDelays = table.freeze({ 2, 4, 8, 16 }), -- 5 load attempts
	releaseDelays = table.freeze({ 1, 2, 4, 8 }), -- 5 final save attempts
	jitter = 0.25,
	retryCooldown = 30,
	autosaveInterval = 60,
	pausedSaveInterval = 15,
	leaseTimeout = 240,
}

local Config = {
	lockTimeout = 300,
	tickSeconds = 5,
	sessions = table.freeze(sessions),
	LEASE_MARGIN = LEASE_MARGIN,
	-- Minimum spacing of grouped PlayerState sends (data-only changes), in
	-- seconds. Status changes and explicit requests are never delayed.
	-- Validated by StateSender.new.
	replicationInterval = 0.1,
}

export type Timings = {
	read lockTimeout: number,
	read tickSeconds: number,
	read sessions: PlayerSessions.Config,
}

local function finiteNumber(value: unknown): number?
	if type(value) == "number" and value == value and math.abs(value) < math.huge then
		return value
	end
	return nil
end

-- Type and range of each value, so the relations below can rely on them.
local function findInvalidValue(config: Timings): string?
	local s = config.sessions
	if type(s) ~= "table" then
		return "sessions is missing"
	end

	-- A list of pairs: keyed by name, a missing (nil) value would vanish.
	local positive: { { name: string, value: unknown } } = {
		{ name = "lockTimeout", value = config.lockTimeout },
		{ name = "tickSeconds", value = config.tickSeconds },
		{ name = "retryCooldown", value = s.retryCooldown },
		{ name = "autosaveInterval", value = s.autosaveInterval },
		{ name = "pausedSaveInterval", value = s.pausedSaveInterval },
		{ name = "leaseTimeout", value = s.leaseTimeout },
	}
	for _, entry in positive do
		local value = finiteNumber(entry.value)
		if not value or value <= 0 then
			return `{entry.name} must be a positive number`
		end
	end
	local jitter = finiteNumber(s.jitter)
	if not jitter or jitter < 0 then
		return "jitter must be a number >= 0"
	end

	local lists: { { name: string, value: { number } } } = {
		{ name = "loadDelays", value = s.loadDelays },
		{ name = "releaseDelays", value = s.releaseDelays },
	}
	for _, entry in lists do
		local list = entry.value
		if type(list) ~= "table" then
			return `{entry.name} must be a list`
		end
		for _, item in list do
			local delay = finiteNumber(item)
			if not delay or delay < 0 then
				return `{entry.name} must contain only numbers >= 0`
			end
		end
	end
	return nil
end

-- Returns nil when the values are safe together, otherwise the reason.
function Config.validate(config: Timings): string?
	local invalid = findInvalidValue(config)
	if invalid then
		return invalid
	end

	local s = config.sessions
	if s.leaseTimeout + LEASE_MARGIN > config.lockTimeout then
		return `leaseTimeout must be at least {LEASE_MARGIN} s shorter than lockTimeout`
	end
	-- One failed autosave must not be enough to pause the player.
	if 2 * (s.autosaveInterval + config.tickSeconds) >= s.leaseTimeout then
		return "leaseTimeout must allow at least two autosaves"
	end

	local shutdownWait = 0
	for _, delay in s.releaseDelays do
		shutdownWait += delay * (1 + s.jitter)
	end
	if shutdownWait > SHUTDOWN_WAIT_LIMIT then
		return "releaseDelays do not fit in the shutdown window"
	end
	return nil
end

return table.freeze(Config)

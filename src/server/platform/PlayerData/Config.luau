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
}

-- Returns nil when the values are safe together, otherwise the reason.
function Config.validate(config: {
	lockTimeout: number,
	tickSeconds: number,
	sessions: PlayerSessions.Config,
}): string?
	local s = config.sessions
	local positive = {
		lockTimeout = config.lockTimeout,
		tickSeconds = config.tickSeconds,
		retryCooldown = s.retryCooldown,
		autosaveInterval = s.autosaveInterval,
		pausedSaveInterval = s.pausedSaveInterval,
		leaseTimeout = s.leaseTimeout,
	}
	for name, value in positive do
		if not (value > 0) then
			return `{name} must be positive`
		end
	end
	if not (s.jitter >= 0) then
		return "jitter must not be negative"
	end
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

--!strict
--[[
	Decides WHEN a player's state ({ status, reason?, retryIn?, data? }) is sent
	to their client. It never decides WHAT the state is, and it never touches
	persistence, locks, pauses or saving: it only paces the PlayerState remote.

	Rules:
	  * a change of status or reason is sent at once (loading, ready, paused,
	    failed: the client must never show an old status);
	  * an explicit request (sync) is sent at once;
	  * a change of data only is sent at once if the last send is at least
	    `interval` seconds old; otherwise it is grouped: one send at the end of
	    the interval. `interval` is a minimum spacing, not a promise of an
	    exact number of sends per second;
	  * every send reads the CURRENT view when it happens, never a stored copy,
	    so a send is always at least as new as the one before it, and the last
	    change always reaches the client;
	  * forget(player) (the player left) invalidates anything scheduled for
	    them. A player who joins again is a new Player object with its own
	    entry, so a callback of the old visit can never send to the new one.

	Dependencies are injected so the timing can be tested with a fake clock:
	  clock()                 elapsed seconds, never jumps
	  delay(seconds, fn)      runs fn once, about `seconds` later
	  interval                minimum spacing of grouped sends, in seconds
	  viewOf(player)          the current view, or nil if there is nothing to send
	  send(player, view)      delivers it
]]

export type View = {
	status: string,
	reason: string?,
	[string]: any,
}

export type Dependencies = {
	read clock: () -> number,
	read delay: (seconds: number, callback: () -> ()) -> (),
	read interval: number,
	read viewOf: (player: Player) -> View?,
	read send: (player: Player, view: View) -> (),
}

type Entry = {
	lastSentAt: number,
	lastStatus: string,
	lastReason: string?,
	-- Identity of the scheduled grouped send; nil when none is scheduled.
	pending: {}?,
}

local StateSender = {}

function StateSender.new(dependencies: Dependencies)
	local interval = dependencies.interval
	assert(
		type(interval) == "number" and interval > 0 and interval < math.huge,
		"StateSender: interval must be a finite number > 0"
	)
	local clock = dependencies.clock

	local entries: { [Player]: Entry } = {}

	-- Sends the current view now. A grouped send still scheduled becomes
	-- pointless and is invalidated.
	local function sendNow(player: Player, view: View)
		local entry = entries[player]
		if entry then
			entry.lastSentAt = clock()
			entry.lastStatus = view.status
			entry.lastReason = view.reason
			entry.pending = nil
		else
			entries[player] = {
				lastSentAt = clock(),
				lastStatus = view.status,
				lastReason = view.reason,
				pending = nil,
			}
		end
		dependencies.send(player, view)
	end

	local sender = {}

	-- Something in the player's state changed.
	function sender.changed(player: Player)
		local view = dependencies.viewOf(player)
		if not view then
			return
		end
		local entry = entries[player]
		if
			not entry
			or view.status ~= entry.lastStatus
			or view.reason ~= entry.lastReason
			or clock() - entry.lastSentAt >= interval
		then
			sendNow(player, view)
			return
		end
		if entry.pending then
			return -- already scheduled; it will read the newest view
		end
		local token = {}
		entry.pending = token
		dependencies.delay(entry.lastSentAt + interval - clock(), function()
			-- Stale if the player left (entry removed or replaced) or if
			-- another send already went out in the meantime.
			if entries[player] ~= entry or entry.pending ~= token then
				return
			end
			entry.pending = nil
			local current = dependencies.viewOf(player)
			if current then
				sendNow(player, current)
			end
		end)
	end

	-- The client asked for its state: send it now.
	function sender.sync(player: Player)
		local view = dependencies.viewOf(player)
		if view then
			sendNow(player, view)
		end
	end

	-- The player left: drop their entry, invalidating anything scheduled.
	function sender.forget(player: Player)
		entries[player] = nil
	end

	return table.freeze(sender)
end

return table.freeze(StateSender)

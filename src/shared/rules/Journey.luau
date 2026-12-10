--!strict
--[[
	A run through the Stages, from leaving the plaza until it ends. Pure: the
	server keeps one per player and decides with it; the client only shows
	what the server says.

	The rules (decided 2026-12-08):
	  * the first Stage of a run is Stage 1, or the Stage a teleport took the
	    player to (startAt);
	  * Stage N + 1 opens only when Stage N was cleared IN THIS RUN; going back
	    to a Stage already open is always allowed;
	  * a horde defeated in this run stays defeated until the next run;
	  * the Return Pads of a Stage work only once that Stage is cleared in
	    this run; a Return Pad pays that Stage's Trophies and ends the run;
	  * walking back to the plaza, dying and choosing Return, or leaving the
	    game also end it. There are no pending Trophies: ending a run loses
	    nothing.

	  Journey.new() -> Journey
	  journey.active() -> boolean
	  journey.canEnter(stage) -> boolean
	  journey.enter(stage)               starts the run if needed
	  journey.startAt(stage)             starts a run at a Stage reached by
	                                     teleport (the caller checks it is open)
	  journey.isCleared(stage) -> boolean
	  journey.clear(stage)
	  journey.cleared() -> { number }    sorted
	  journey.finish()
]]

export type Journey = {
	read active: () -> boolean,
	read canEnter: (stage: number) -> boolean,
	read enter: (stage: number) -> (),
	read startAt: (stage: number) -> (),
	read isCleared: (stage: number) -> boolean,
	read clear: (stage: number) -> (),
	read cleared: () -> { number },
	read finish: () -> (),
}

local Journey = {}

-- The Stage a run may start at (step 6 adds teleport targets).
local FIRST_STAGE = 1

function Journey.new(): Journey
	local running = false
	local start: number? = nil
	local clearedSet: { [number]: boolean } = {}

	local journey = {}

	function journey.active(): boolean
		return running
	end

	function journey.canEnter(stage: number): boolean
		if not running then
			return stage == FIRST_STAGE
		end
		return stage == start or clearedSet[stage] == true or clearedSet[stage - 1] == true
	end

	function journey.enter(stage: number)
		assert(journey.canEnter(stage), `Journey.enter: Stage {stage} is not open`)
		if not running then
			running = true
			start = stage
		end
	end

	function journey.startAt(stage: number)
		assert(not running, "Journey.startAt: a run is already going")
		running = true
		start = stage
	end

	function journey.isCleared(stage: number): boolean
		return clearedSet[stage] == true
	end

	function journey.clear(stage: number)
		assert(running, "Journey.clear: no run")
		clearedSet[stage] = true
	end

	function journey.cleared(): { number }
		local list = {}
		for stage in clearedSet do
			table.insert(list, stage)
		end
		table.sort(list)
		return list
	end

	function journey.finish()
		running = false
		start = nil
		table.clear(clearedSet)
	end

	return table.freeze(journey)
end

return table.freeze(Journey)

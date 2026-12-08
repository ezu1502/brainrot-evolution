--!strict
--[[
	Turns passing time into whole events at a steady rate, carrying the
	fraction over, so the rate is exact over time whatever the frame rate.
	Used by the auto-clickers: the server to credit clicks, the client to
	predict them at the same pace.

	  local pacer = Pacer.new(perSecond, maxStep)
	  pacer.step(dt) -> number   events due in this step (0, 1, 2...)
	  pacer.reset()              drops the carried fraction

	maxStep caps one step's time: after a long stall (a frozen server, a
	minimized client) it does not pour out a burst of events at once.
]]

local Pacer = {}

export type Pacer = {
	read step: (dt: number) -> number,
	read reset: () -> (),
}

local function isPositive(value: unknown): boolean
	return type(value) == "number" and value == value and value > 0 and value < math.huge
end

function Pacer.new(perSecond: number, maxStep: number): Pacer
	assert(isPositive(perSecond), "Pacer.new: perSecond must be a finite number > 0")
	assert(isPositive(maxStep), "Pacer.new: maxStep must be a finite number > 0")
	local carried = 0

	local function step(dt: number): number
		if not (dt > 0) then -- also refuses NaN
			return 0
		end
		carried += math.min(dt, maxStep) * perSecond
		local due = math.floor(carried)
		carried -= due
		return due
	end

	local function reset()
		carried = 0
	end

	return table.freeze({ step = step, reset = reset })
end

return table.freeze(Pacer)

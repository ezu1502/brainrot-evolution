--!strict
--[[
	Tells when the shown Level went UP, so the client celebrates it once. The
	first Level seen (joining) and a Level that went down (a reset) are not
	celebrated.
]]

local LevelTracker = {}

function LevelTracker.new()
	local last: number? = nil
	local tracker = {}

	-- Records the Level now shown; returns true if it is higher than before.
	function tracker.observe(level: number): boolean
		local previous = last
		last = level
		return previous ~= nil and level > previous
	end

	-- Forget the last Level (the shown Power went away).
	function tracker.reset()
		last = nil
	end

	return table.freeze(tracker)
end

return table.freeze(LevelTracker)

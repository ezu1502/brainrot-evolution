--!strict
--[[
	For loops that work on every player: one player's error must not stop the
	others. run(player, work) calls work and swallows its error, reporting it
	once per player (these loops run many times a second, so reporting every
	time would flood the Output).

	  local guard = PerPlayer.new("auto click", warn)
	  guard.run(player, function() ... end) -> boolean  whether it succeeded

	work must not yield.
]]

local PerPlayer = {}

function PerPlayer.new(what: string, log: (message: string) -> ())
	-- Weak keys: a player who left is forgotten on their own.
	local reported = setmetatable({} :: { [any]: boolean }, { __mode = "k" })

	local guard = {}

	function guard.run(player: Player, work: () -> ()): boolean
		local ok, message = pcall(work)
		if not ok and not reported[player] then
			reported[player] = true
			log(`{what} failed for {player.Name}: {message}`)
		end
		return ok
	end

	return table.freeze(guard)
end

return table.freeze(PerPlayer)

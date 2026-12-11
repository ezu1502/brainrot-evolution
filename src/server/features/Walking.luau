--!strict
--[[
	The walking speed from the Movement Speed Upgrade (Phase 5). Every
	`EVERY` seconds each player's character gets the speed their data gives:
	this covers a new character, the data arriving and an Upgrade bought,
	with no hooks into those. A player whose data is not there keeps what
	they have.

	Dependencies are injected so tests can run it without Roblox services:
	  players      () -> { Player }
	  playerData   { get(player) -> data? }
	  setSpeed     (player, speed) -> ()   sets the character's walk speed;
	               does nothing without a character
	  onHeartbeat  (callback(dt)) -> ()
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Stats = require(ReplicatedStorage.Shared.rules.Stats)

export type Dependencies = {
	read players: () -> { Player },
	read playerData: { read get: (player: Player) -> any },
	read setSpeed: (player: Player, speed: number) -> (),
	read onHeartbeat: (callback: (dt: number) -> ()) -> (),
}

local Walking = {}

Walking.EVERY = 0.5

function Walking.new(dependencies: Dependencies)
	local feature = {}

	-- Gives every player the speed of their data.
	function feature.apply()
		for _, player in dependencies.players() do
			local data = dependencies.playerData.get(player)
			if data then
				dependencies.setSpeed(player, Stats.walkSpeedOf(data))
			end
		end
	end

	function feature.init()
		local waited = 0
		dependencies.onHeartbeat(function(dt: number)
			waited += dt
			if waited >= Walking.EVERY then
				waited = 0
				feature.apply()
			end
		end)
	end

	return table.freeze(feature)
end

return table.freeze(Walking)

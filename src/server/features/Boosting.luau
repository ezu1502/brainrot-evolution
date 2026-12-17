--!strict
--[[
	Potions on the server (Phase 8, decided 2026-12-14). The game gives them
	(playtime rewards, daily login, quests, codes: later steps); the client
	never asks for one.

	  grant(player, kind, seconds)   adds the time to that potion (the same
	                                 potion again adds time, never its
	                                 effect) and tells the client
	                                 (PotionGranted { kind, seconds, left })
	  countdown(seconds)             takes that time off every active potion
	                                 of every player in the server

	Time runs only while the player plays: every Balance.potions.tickEvery
	seconds the server takes that much off the potions of the players in
	the server (one small change of the `potions` section, only for players
	with one active). What a potion does is read from the data by
	Stats.potionFactorOf, on both sides.

	Dependencies are injected so tests can run it without Roblox services:
	  net         { send(name, player, payload) }
	  playerData  { get(player) -> data?, update(player, mutator, sections?) }
	  players     () -> { Player }
	  onHeartbeat (callback(dt))
	  rules       Potions rules (optional)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Potions = require(ReplicatedStorage.Shared.rules.Potions)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local PerPlayer = require(script.Parent.Parent.platform.PerPlayer)

export type Dependencies = {
	read net: {
		read send: (name: string, player: Player, payload: unknown) -> (),
	},
	read playerData: {
		read get: (player: Player) -> any,
		read update: (player: Player, mutator: (draft: any) -> (), sections: { string }?) -> boolean,
	},
	read players: () -> { Player },
	read onHeartbeat: (callback: (dt: number) -> ()) -> (),
	read rules: Potions.Rules?,
}

local Boosting = {}

function Boosting.new(dependencies: Dependencies)
	-- One player's error stays with them (Phase 10.5).
	local guard = PerPlayer.new("potions", warn)
	local rules = dependencies.rules or Potions.default
	local playerData = dependencies.playerData

	local feature = {}

	function feature.grant(player: Player, kind: string, seconds: number): boolean
		if type(kind) ~= "string" or not rules.has(kind) then
			return false
		end
		if type(seconds) ~= "number" or seconds ~= seconds or seconds <= 0 or seconds == math.huge then
			return false
		end
		if playerData.get(player) == nil then
			return false
		end
		local left = 0
		local done = playerData.update(player, function(draft: any)
			Stats.addPotion(draft, kind, seconds)
			left = Stats.potionSecondsOf(draft, kind)
		end, Stats.POTION_SECTIONS)
		if done then
			dependencies.net.send("PotionGranted", player, { kind = kind, seconds = seconds, left = left })
		end
		return done
	end

	-- Whether any potion of the data is running.
	local function anyActive(data: any): boolean
		for _, kind in rules.kinds() do
			if Stats.potionSecondsOf(data, kind) > 0 then
				return true
			end
		end
		return false
	end

	function feature.countdown(seconds: number)
		for _, player in dependencies.players() do
			guard.run(player, function()
				local data = playerData.get(player)
				if data and anyActive(data) then
					playerData.update(player, function(draft: any)
						for kind, left in draft.potions do
							if type(left) == "number" and left > 0 then
								local after = left - seconds
								-- A potion that ran out leaves no entry behind.
								draft.potions[kind] = if after > 0 then after else nil
							end
						end
					end, Stats.POTION_SECTIONS)
				end
			end)
		end
	end

	function feature.init()
		local waited = 0
		dependencies.onHeartbeat(function(dt: number)
			waited += dt
			local every = rules.tickEvery()
			if waited >= every then
				waited -= every
				feature.countdown(every)
			end
		end)
	end

	return table.freeze(feature)
end

return table.freeze(Boosting)

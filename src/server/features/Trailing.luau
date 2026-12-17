--!strict
--[[
	Trails on the server (Phase 7, decided 2026-12-12). The client only asks;
	the server checks everything and decides, each action all or nothing:

	  buy(player, id)         a trail for sale, not owned yet, with the
	                          Trophies: takes its price, adds it and equips it
	                          (a trail just bought is worn). Tells the client
	                          (TrailUnlocked). Any order: the price sets the
	                          pace.
	  equip(player, id)       one owned trail; unequip(player) wears none

	A special trail is never sold for Trophies. One with a Game Pass
	(Balance.trails pass, Phase 9) is given by the server once Roblox says
	the player owns the pass (checked every LOOK_EVERY seconds: a purchase,
	or the data loading after the passes), equipped at once, and told
	(TrailUnlocked); it stays owned.

	  grantPassTrails(player)  gives the paid trails whose pass is owned

	The worn trail is published on each player every LOOK_EVERY seconds
	(setTrail: its id, "" for none), so every client can draw everyone's.

	Dependencies are injected so tests can run it without Roblox services:
	  net         { on(name, handler), send(name, player, payload) }
	  playerData  { get(player) -> data?, update(player, mutator, sections?) }
	  players     () -> { Player }
	  onHeartbeat (callback(dt))
	  setTrail    (player, id) -> ()    publishes the worn trail
	  ownsPass    (player, key) -> boolean   (optional; missing: never)
	  rules       Trails rules (optional)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Trails = require(ReplicatedStorage.Shared.rules.Trails)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local PerPlayer = require(script.Parent.Parent.platform.PerPlayer)

export type Dependencies = {
	read net: {
		read on: (name: string, handler: (player: Player, ...any) -> ()) -> (),
		read send: (name: string, player: Player, payload: unknown) -> (),
	},
	read playerData: {
		read get: (player: Player) -> any,
		read update: (player: Player, mutator: (draft: any) -> (), sections: { string }?) -> boolean,
	},
	read players: () -> { Player },
	read onHeartbeat: (callback: (dt: number) -> ()) -> (),
	read setTrail: (player: Player, id: string) -> (),
	read ownsPass: ((player: Player, key: string) -> boolean)?,
	read rules: Trails.Rules?,
}

local Trailing = {}

Trailing.LOOK_EVERY = 1

function Trailing.new(dependencies: Dependencies)
	-- One player's error stays with them (Phase 10.5).
	local guard = PerPlayer.new("trails", warn)
	local rules = dependencies.rules or Trails.default
	local playerData = dependencies.playerData

	local feature = {}

	function feature.buy(player: Player, id: string): boolean
		if type(id) ~= "string" or not rules.forSale(id) then
			return false
		end
		local data = playerData.get(player)
		local price = rules.priceOf(id)
		if data == nil or Stats.ownsTrail(data, id) or BigNum.lt(Stats.trophiesOf(data), price) then
			return false
		end
		local done = playerData.update(player, function(draft: any)
			assert(not Stats.ownsTrail(draft, id), "already owned")
			assert(BigNum.gte(Stats.trophiesOf(draft), price), "not enough Trophies")
			Stats.setTrophies(draft, BigNum.sub(Stats.trophiesOf(draft), price))
			Stats.addTrail(draft, id)
			Stats.equipTrail(draft, id)
		end, Stats.TRAIL_AND_STATS_SECTIONS)
		if done then
			dependencies.net.send("TrailUnlocked", player, { id = id })
		end
		return done
	end

	function feature.equip(player: Player, id: string): boolean
		local data = playerData.get(player)
		if data == nil or type(id) ~= "string" or not Stats.ownsTrail(data, id) or not rules.has(id) then
			return false
		end
		if Stats.equippedTrailOf(data) == id then
			return true
		end
		return playerData.update(player, function(draft: any)
			Stats.equipTrail(draft, id)
		end, Stats.TRAIL_SECTIONS)
	end

	function feature.unequip(player: Player): boolean
		local data = playerData.get(player)
		if data == nil or Stats.equippedTrailOf(data) == nil then
			return false
		end
		return playerData.update(player, function(draft: any)
			Stats.equipTrail(draft, nil)
		end, Stats.TRAIL_SECTIONS)
	end

	function feature.grantPassTrails(player: Player): boolean
		local ownsPass = dependencies.ownsPass
		local data = playerData.get(player)
		if ownsPass == nil or data == nil then
			return false
		end
		local due: { string } = {}
		for _, id in rules.paidTrails() do
			local pass = rules.passOf(id)
			if pass and not Stats.ownsTrail(data, id) and ownsPass(player, pass) then
				table.insert(due, id)
			end
		end
		if #due == 0 then
			return false
		end
		local done = playerData.update(player, function(draft: any)
			for _, id in due do
				if not Stats.ownsTrail(draft, id) then
					Stats.addTrail(draft, id)
					Stats.equipTrail(draft, id)
				end
			end
		end, Stats.TRAIL_SECTIONS)
		if done then
			for _, id in due do
				dependencies.net.send("TrailUnlocked", player, { id = id })
			end
		end
		return done
	end

	-- The id of the trail the player wears ("" for none).
	function feature.lookOf(data: any): string
		local equipped = Stats.equippedTrailOf(data)
		return if equipped and rules.has(equipped) then equipped else ""
	end

	function feature.publishLooks()
		for _, player in dependencies.players() do
			guard.run(player, function()
				local data = playerData.get(player)
				if data then
					dependencies.setTrail(player, feature.lookOf(data))
				end
			end)
		end
	end

	function feature.init()
		local waited = 0
		dependencies.onHeartbeat(function(dt: number)
			waited += dt
			if waited >= Trailing.LOOK_EVERY then
				waited = 0
				for _, player in dependencies.players() do
					guard.run(player, function()
						feature.grantPassTrails(player)
					end)
				end
				feature.publishLooks()
			end
		end)
		dependencies.net.on("BuyTrail", function(player: Player, id: string)
			feature.buy(player, id)
		end)
		dependencies.net.on("TrailEquip", function(player: Player, id: string)
			feature.equip(player, id)
		end)
		dependencies.net.on("TrailUnequip", function(player: Player)
			feature.unequip(player)
		end)
	end

	return table.freeze(feature)
end

return table.freeze(Trailing)

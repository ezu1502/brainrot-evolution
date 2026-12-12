--!strict
--[[
	Buying Upgrades with Trophies (Phase 5), run by the server: the client
	only asks BuyUpgrade(id); the server checks that the Upgrade exists, is
	below its last level and that the player has the Trophies, then takes the
	price and raises the level, in one update. The new Trophies and level
	reach the client with the player's data, like any change.

	One level per request. Allowed anywhere, a run included. Like any change,
	only while the data may change (status "ready"): otherwise it is refused,
	never queued.

	Dependencies are injected so tests can run it without Roblox services:
	  net         { on(name, handler) }
	  playerData  { get(player) -> data?, update(player, mutator) -> boolean }
	  upgrades    Upgrades rules (optional: Upgrades.default; tests pass others)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local Upgrades = require(ReplicatedStorage.Shared.rules.Upgrades)

export type Dependencies = {
	read net: {
		read on: (name: string, handler: (player: Player, ...any) -> ()) -> (),
	},
	read playerData: {
		read get: (player: Player) -> any,
		read update: (player: Player, mutator: (draft: any) -> (), sections: { string }?) -> boolean,
	},
	read upgrades: Upgrades.Rules?,
}

local Upgrading = {}

function Upgrading.new(dependencies: Dependencies)
	local rules = dependencies.upgrades or Upgrades.default
	local playerData = dependencies.playerData

	-- The price of the next level, or nil when it cannot be bought now.
	local function priceFor(data: any, id: string): BigNum.BigNum?
		if not rules.has(id) then
			return nil
		end
		local level = Stats.upgradeLevelOf(data, id)
		if level >= rules.maxLevel(id) then
			return nil
		end
		local cost = rules.costOf(id, level)
		if cost == nil or BigNum.lt(Stats.trophiesOf(data), cost) then
			return nil
		end
		return cost
	end

	local feature = {}

	-- Buys one level if allowed; returns whether it happened.
	function feature.buy(player: Player, id: string): boolean
		local data = playerData.get(player)
		if data == nil or priceFor(data, id) == nil then
			return false
		end
		return playerData.update(player, function(draft: any)
			-- Checked again on the draft (get and update run back to back).
			local cost = priceFor(draft, id)
			assert(cost, "Upgrade not affordable")
			Stats.setTrophies(draft, BigNum.sub(Stats.trophiesOf(draft), cost))
			Stats.setUpgradeLevel(draft, id, Stats.upgradeLevelOf(draft, id) + 1)
		end, Stats.SECTIONS)
	end

	function feature.init()
		dependencies.net.on("BuyUpgrade", function(player: Player, id: string)
			feature.buy(player, id)
		end)
	end

	return table.freeze(feature)
end

return table.freeze(Upgrading)

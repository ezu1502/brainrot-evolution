--!strict
--[[
	The SHOP's Trophy part on the server (Phase 9, decided 2026-12-16). The
	client only asks; the server checks and decides, all or nothing:

	  buyPotion(player, kind)   a potion sold in the shop, with the Trophies
	                            (its price follows the best Stage cleared):
	                            takes the price and adds the potion's time,
	                            like a potion earned (PotionGranted tells
	                            the client)

	The Robux part needs nothing here: Game Passes and the paid eggs are
	bought through Roblox (Entitlements, Purchases, Petting).

	Dependencies are injected so tests can run it without Roblox services:
	  net         { on(name, handler), send(name, player, payload) }
	  playerData  { get(player) -> data?, update(player, mutator, sections?) }
	  rules       Shop rules (optional)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Shop = require(ReplicatedStorage.Shared.rules.Shop)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)

export type Dependencies = {
	read net: {
		read on: (name: string, handler: (player: Player, ...any) -> ()) -> (),
		read send: (name: string, player: Player, payload: unknown) -> (),
	},
	read playerData: {
		read get: (player: Player) -> any,
		read update: (player: Player, mutator: (draft: any) -> (), sections: { string }?) -> boolean,
	},
	read rules: Shop.Rules?,
}

local Shopping = {}

Shopping.SECTIONS = table.freeze({ "stats", "potions" })

function Shopping.new(dependencies: Dependencies)
	local rules = dependencies.rules or Shop.default
	local playerData = dependencies.playerData

	local feature = {}

	function feature.buyPotion(player: Player, kind: string): boolean
		local potion = if type(kind) == "string" then rules.potion(kind) else nil
		local data = playerData.get(player)
		if potion == nil or data == nil then
			return false
		end
		local price = rules.priceOf(kind, Stats.highestStageClearedOf(data))
		if BigNum.lt(Stats.trophiesOf(data), price) then
			return false
		end
		local left = 0
		local done = playerData.update(player, function(draft: any)
			-- The best Stage cannot change in between, so neither can the price.
			assert(BigNum.gte(Stats.trophiesOf(draft), price), "not enough Trophies")
			Stats.setTrophies(draft, BigNum.sub(Stats.trophiesOf(draft), price))
			Stats.addPotion(draft, kind, potion.seconds)
			left = Stats.potionSecondsOf(draft, kind)
		end, Shopping.SECTIONS)
		if done then
			dependencies.net.send("PotionGranted", player, { kind = kind, seconds = potion.seconds, left = left })
		end
		return done
	end

	function feature.init()
		dependencies.net.on("BuyPotion", function(player: Player, kind: string)
			feature.buyPotion(player, kind)
		end)
	end

	return table.freeze(feature)
end

return table.freeze(Shopping)

--!strict
--[[
	Buying and equipping Brainrots (Phase 6), run by the server. The player
	uses a podium's E button (WorldBrainrots); the server checks everything
	again and decides:

	  buy(player, index)    the podium's Brainrot exists, is not owned, the
	                        player stands near that podium and has the
	                        Trophies: the price is taken, it is owned and
	                        equipped at once (buying always equips), and the
	                        client is told (BrainrotUnlocked) for the banner
	  equip(player, index)  owned, not already equipped, near the podium

	Both are all or nothing (one data update), refused while the data cannot
	change, and allowed anywhere the podium is, a run included. Anything
	refused changes nothing.

	The look until the 3D models (Phase 6): every LOOK_EVERY seconds each
	player's body wears the colour of the Brainrot equipped (BrainrotLooks),
	set here on the server so everyone sees it; with none, it is left as is.
	This covers a new character, the data arriving and a purchase alike.

	Dependencies are injected so tests can run it without Roblox services:
	  net         { send(name, player, payload) }
	  playerData  { get(player) -> data?, update(player, mutator, sections?) }
	  positionOf  (player) -> Vector3?   where the character is
	  podiumAt    (index) -> Vector3?    where that podium's E button is
	  rules       Brainrots rules (optional: Brainrots.default)
	  players     () -> { Player }
	  setColor    (player, Color3) -> ()   paints the character's body;
	              nothing without a character
	  onHeartbeat (callback(dt)) -> ()
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Brainrots = require(ReplicatedStorage.Shared.rules.Brainrots)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local BrainrotLooks = require(ReplicatedStorage.Shared.content.BrainrotLooks)

export type Dependencies = {
	read net: {
		read send: (name: string, player: Player, payload: unknown) -> (),
	},
	read playerData: {
		read get: (player: Player) -> any,
		read update: (player: Player, mutator: (draft: any) -> (), sections: { string }?) -> boolean,
	},
	read positionOf: (player: Player) -> Vector3?,
	read podiumAt: (index: number) -> Vector3?,
	read rules: Brainrots.Rules?,
	read players: () -> { Player },
	read setColor: (player: Player, color: Color3) -> (),
	read onHeartbeat: (callback: (dt: number) -> ()) -> (),
}

local Brainrotting = {}

-- How far from the podium's E button a use still counts, in studs: the
-- button's reach plus room for lag and the character's size.
Brainrotting.REACH = 16
Brainrotting.LOOK_EVERY = 0.5

function Brainrotting.new(dependencies: Dependencies)
	local rules = dependencies.rules or Brainrots.default
	local playerData = dependencies.playerData

	-- The podium's Brainrot, if the player stands near that podium.
	local function brainrotNear(player: Player, index: number): string?
		if type(index) ~= "number" then
			return nil
		end
		local id = rules.idAt(index)
		local at = dependencies.podiumAt(index)
		local position = dependencies.positionOf(player)
		if id == nil or at == nil or position == nil then
			return nil
		end
		if (position - at).Magnitude > Brainrotting.REACH then
			return nil
		end
		return id
	end

	local function canBuy(data: any, id: string): boolean
		return not Stats.ownsBrainrot(data, id) and BigNum.gte(Stats.trophiesOf(data), rules.priceOf(id))
	end

	local feature = {}

	function feature.buy(player: Player, index: number): boolean
		local id = brainrotNear(player, index)
		local data = playerData.get(player)
		if id == nil or data == nil or not canBuy(data, id) then
			return false
		end
		local bought = playerData.update(player, function(draft: any)
			-- Checked again on the draft (get and update run back to back).
			assert(canBuy(draft, id), "Brainrot not for sale")
			Stats.setTrophies(draft, BigNum.sub(Stats.trophiesOf(draft), rules.priceOf(id)))
			Stats.addBrainrot(draft, id)
			Stats.equipBrainrot(draft, id)
		end, Stats.SECTIONS)
		if bought then
			dependencies.net.send("BrainrotUnlocked", player, { id = id })
		end
		return bought
	end

	function feature.equip(player: Player, index: number): boolean
		local id = brainrotNear(player, index)
		local data = playerData.get(player)
		if id == nil or data == nil or not Stats.ownsBrainrot(data, id) or Stats.equippedBrainrotOf(data) == id then
			return false
		end
		return playerData.update(player, function(draft: any)
			Stats.equipBrainrot(draft, id)
		end, Stats.SECTIONS)
	end

	-- Paints every player in the colour of the Brainrot they wear.
	function feature.applyLooks()
		for _, player in dependencies.players() do
			local data = playerData.get(player)
			local id = if data then Stats.equippedBrainrotOf(data) else nil
			if id then
				dependencies.setColor(player, (BrainrotLooks.colors :: { [string]: Color3 })[id] or BrainrotLooks.DEFAULT)
			end
		end
	end

	function feature.init()
		local waited = 0
		dependencies.onHeartbeat(function(dt: number)
			waited += dt
			if waited >= Brainrotting.LOOK_EVERY then
				waited = 0
				feature.applyLooks()
			end
		end)
	end

	return table.freeze(feature)
end

return table.freeze(Brainrotting)

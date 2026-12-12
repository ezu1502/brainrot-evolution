--!strict
--[[
	Pets on the server (Phase 7). The client only asks; the server checks
	everything and decides, each action all or nothing:

	  openEgg(player, index)  at egg stand N (Hold to Open): near it, enough
	                          Trophies, room in the inventory. Takes the price,
	                          draws a pet with the player's Pet Luck
	                          (shared/rules/Draw), adds it and equips it if a
	                          slot is free. Tells the client (PetHatched) and,
	                          for Mythic and Secret, announces it (LuckyRoll).
	  equip(player, uid)      a free slot is needed
	  unequip(player, uid)
	  equipBest(player)       the strongest pets in every slot
	  sell(player, uid)       gives back the pet's price (Pets.sellPriceOf),
	                          equipped or not
	  fuse(player, species, tier)  at the Pet Fuser: `fuse` equal pets
	                          (unequipped first) become one of the next tier,
	                          equipped if any of them was

	Announcements (decided 2026-12-11): a Mythic or Secret roll is told to
	every player in the server who has them on (settings); a Secret's name is
	hidden.

	Dependencies are injected so tests can run it without Roblox services:
	  net         { on(name, handler), send(name, player, payload) }
	  playerData  { get(player) -> data?, update(player, mutator, sections?) }
	  positionOf  (player) -> Vector3?
	  eggAt       (index) -> Vector3?   where egg stand N's E button is
	  fuserAt     () -> Vector3?        where the Pet Fuser is (nil: none yet)
	  random      () -> number in [0, 1)
	  players     () -> { Player }
	  nameOf      (player) -> string    shown in announcements
	  rules       Pets rules (optional)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Draw = require(ReplicatedStorage.Shared.rules.Draw)
local Pets = require(ReplicatedStorage.Shared.rules.Pets)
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
	read positionOf: (player: Player) -> Vector3?,
	read eggAt: (index: number) -> Vector3?,
	read fuserAt: () -> Vector3?,
	read random: () -> number,
	read players: () -> { Player },
	read nameOf: (player: Player) -> string,
	read rules: Pets.Rules?,
}

local Petting = {}

-- How far from an egg stand's or the Fuser's button a use still counts.
Petting.REACH = 16
-- Rarities announced to the whole server.
Petting.ANNOUNCED = table.freeze({ mythic = true, secret = true })

function Petting.new(dependencies: Dependencies)
	local rules = dependencies.rules or Pets.default
	local playerData = dependencies.playerData

	local function near(player: Player, at: Vector3?): boolean
		local position = dependencies.positionOf(player)
		return at ~= nil and position ~= nil and (position - at).Magnitude <= Petting.REACH
	end

	local function announce(player: Player, rarity: string, item: string)
		if not (Petting.ANNOUNCED :: { [string]: boolean })[rarity] then
			return
		end
		local payload = {
			name = dependencies.nameOf(player),
			kind = "pet",
			rarity = rarity,
			item = if rarity == "secret" then nil else item, -- a Secret stays secret
		}
		for _, other in dependencies.players() do
			local data = playerData.get(other)
			if data == nil or Stats.announcementsOn(data) then
				dependencies.net.send("LuckyRoll", other, payload)
			end
		end
	end

	-- The equipped pets beyond the slots (after a Rebirth nothing changes,
	-- but a lowered Upgrade could): dropped from the list.
	local function trimEquipped(draft: any)
		local equipped = Stats.equippedPetsOf(draft)
		while #equipped > Stats.petSlotsOf(draft) do
			table.remove(equipped)
		end
	end

	local feature = {}

	function feature.openEgg(player: Player, index: number): boolean
		local egg = if type(index) == "number" then rules.eggAt(index) else nil
		if egg == nil or not near(player, dependencies.eggAt(index)) then
			return false
		end
		local data = playerData.get(player)
		local price = rules.eggPrice(egg)
		if data == nil or BigNum.lt(Stats.trophiesOf(data), price) or Stats.petCount(data) >= rules.inventory() then
			return false
		end
		local chances = Draw.chances(rules.eggEntries(egg), Stats.petLuckOf(data))
		local species = Draw.pick(chances, dependencies.random())
		local uid: string? = nil
		local done = playerData.update(player, function(draft: any)
			assert(BigNum.gte(Stats.trophiesOf(draft), price), "not enough Trophies")
			assert(Stats.petCount(draft) < rules.inventory(), "inventory full")
			Stats.setTrophies(draft, BigNum.sub(Stats.trophiesOf(draft), price))
			uid = Stats.addPet(draft, species, 0)
			if #Stats.equippedPetsOf(draft) < Stats.petSlotsOf(draft) then
				Stats.equipPet(draft, uid :: string)
			end
		end, Stats.PET_AND_STATS_SECTIONS)
		if not done then
			return false
		end
		local rarity = rules.species(species).rarity
		dependencies.net.send("PetHatched", player, { uid = uid, species = species, tier = 0, rarity = rarity, egg = egg })
		announce(player, rarity, species)
		return true
	end

	function feature.equip(player: Player, uid: string): boolean
		local data = playerData.get(player)
		if data == nil or type(uid) ~= "string" or Stats.petsOf(data)[uid] == nil then
			return false
		end
		if table.find(Stats.equippedPetsOf(data), uid) or #Stats.equippedPetsOf(data) >= Stats.petSlotsOf(data) then
			return false
		end
		return playerData.update(player, function(draft: any)
			Stats.equipPet(draft, uid)
			trimEquipped(draft)
		end, Stats.PET_SECTIONS)
	end

	function feature.unequip(player: Player, uid: string): boolean
		local data = playerData.get(player)
		if data == nil or type(uid) ~= "string" or not table.find(Stats.equippedPetsOf(data), uid) then
			return false
		end
		return playerData.update(player, function(draft: any)
			Stats.unequipPet(draft, uid)
		end, Stats.PET_SECTIONS)
	end

	-- The strongest pets, as many as there are slots.
	function feature.equipBest(player: Player): boolean
		local data = playerData.get(player)
		if data == nil then
			return false
		end
		return playerData.update(player, function(draft: any)
			local list = {}
			for uid in Stats.petsOf(draft) do
				table.insert(list, uid)
			end
			table.sort(list, function(a: string, b: string): boolean
				local ma, mb = Stats.petMultiplierOf(draft, a), Stats.petMultiplierOf(draft, b)
				if ma ~= mb then
					return ma > mb
				end
				return (tonumber(a) :: number) < (tonumber(b) :: number)
			end)
			table.clear(draft.pets.equipped)
			for index = 1, math.min(#list, Stats.petSlotsOf(draft)) do
				if Stats.petMultiplierOf(draft, list[index]) > 0 then
					table.insert(draft.pets.equipped, list[index])
				end
			end
		end, Stats.PET_SECTIONS)
	end

	function feature.sell(player: Player, uid: string): boolean
		local data = playerData.get(player)
		local pet = if data and type(uid) == "string" then Stats.petsOf(data)[uid] else nil
		if pet == nil or not rules.hasSpecies(pet.s) or pet.t >= rules.tierCount() then
			return false
		end
		local value = rules.sellPriceOf(pet.s, pet.t)
		return playerData.update(player, function(draft: any)
			assert(Stats.petsOf(draft)[uid], "pet gone")
			Stats.removePet(draft, uid)
			Stats.addTrophies(draft, value)
		end, Stats.PET_AND_STATS_SECTIONS)
	end

	-- The uids of `fuse` pets of that species and tier, unequipped first.
	local function fusable(data: any, species: string, tier: number): { string }?
		local equipped = Stats.equippedPetsOf(data)
		local free, worn = {}, {}
		for uid, pet in Stats.petsOf(data) do
			if pet.s == species and pet.t == tier then
				table.insert(if table.find(equipped, uid) then worn else free, uid)
			end
		end
		local byNumber = function(a: string, b: string): boolean
			return (tonumber(a) :: number) < (tonumber(b) :: number)
		end
		table.sort(free, byNumber)
		table.sort(worn, byNumber)
		local chosen = {}
		for _, list in { free, worn } do
			for _, uid in list do
				if #chosen < rules.fuseCount() then
					table.insert(chosen, uid)
				end
			end
		end
		return if #chosen == rules.fuseCount() then chosen else nil
	end

	function feature.fuse(player: Player, species: string, tier: number): boolean
		if not near(player, dependencies.fuserAt()) then
			return false
		end
		if type(species) ~= "string" or not rules.hasSpecies(species) then
			return false
		end
		if type(tier) ~= "number" or tier % 1 ~= 0 or tier < 0 or tier >= rules.tierCount() - 1 then
			return false -- a Galaxy cannot be fused further
		end
		local data = playerData.get(player)
		if data == nil or fusable(data, species, tier) == nil then
			return false
		end
		local made: string? = nil
		local done = playerData.update(player, function(draft: any)
			local chosen = fusable(draft, species, tier)
			assert(chosen, "not enough pets to fuse")
			local wasWorn = false
			for _, uid in chosen do
				if table.find(Stats.equippedPetsOf(draft), uid) then
					wasWorn = true
				end
				Stats.removePet(draft, uid)
			end
			made = Stats.addPet(draft, species, tier + 1)
			if wasWorn then
				Stats.equipPet(draft, made :: string)
			end
		end, Stats.PET_SECTIONS)
		if done then
			dependencies.net.send("PetFused", player, { uid = made, species = species, tier = tier + 1 })
		end
		return done
	end

	function feature.init()
		dependencies.net.on("PetEquip", function(player: Player, uid: string)
			feature.equip(player, uid)
		end)
		dependencies.net.on("PetUnequip", function(player: Player, uid: string)
			feature.unequip(player, uid)
		end)
		dependencies.net.on("PetEquipBest", function(player: Player)
			feature.equipBest(player)
		end)
		dependencies.net.on("PetSell", function(player: Player, uid: string)
			feature.sell(player, uid)
		end)
		dependencies.net.on("PetFuse", function(player: Player, species: string, tier: number)
			feature.fuse(player, species, tier)
		end)
	end

	return table.freeze(feature)
end

return table.freeze(Petting)

--!strict
--[[
	Pets on the server (Phase 7). The client only asks; the server checks
	everything and decides, each action all or nothing:

	  openEgg(player, index, count)  at egg stand N (the egg popup's Open 1,
	                          3 or 10: Balance.pets.opens): near it, Trophies
	                          for all, room for all. Takes the prices, draws
	                          each pet with the player's Pet Luck
	                          (shared/rules/Draw), adds them, equips into free
	                          slots. Tells the client (PetHatched, all the pets
	                          of the press) and announces Mythic and Secret
	                          (LuckyRoll).
	  setAutoHatch(player, index)  Auto Hatch (paid: entitlement "autoHatch"):
	                          opens one egg of stand `index` every
	                          autoHatchEvery seconds while near it and able
	                          to; 0 turns it off. It turns itself off when an
	                          egg cannot be opened, and is off on every join
	                          (AutoHatchState tells the client).
	  equip(player, uid)      a free slot is needed
	  unequip(player, uid)
	  equipBest(player)       the strongest pets in every slot
	  sell(player, uid)       gives back the pet's price (Pets.sellPriceOf),
	                          equipped or not
	  fuse(player, species, tier)  at the Pet Fuser: `fuse` equal pets
	                          (unequipped first) become one of the next tier,
	                          equipped if any of them was

	Paid eggs (Robux, Phase 9, decided 2026-12-16): OpenEgg at a paid egg's
	stand asks Roblox to open the purchase (promptProduct) when the player
	may buy paid random items (paidEggsAllowed: PolicyService), is near and
	has room; nothing is given then. The purchase gives the pets (grantEgg,
	inside the purchase's data change; afterGrant tells and announces). The
	chances are fixed (no Pet Luck) and the pets are marked paid (sell for 0).
	Pets that do not fit become credits of that egg, opened later with
	useEggCredit (up to the largest purchase at a time) when there is room.
	Where paid random items are not allowed, a purchase that got through
	anyway (bought outside the game's button) is kept whole as credits, and
	credits are not opened there (Phase 10.5).
	The SHOP sells the paid eggs too (BuyPaidEgg): the same checks, but from
	anywhere (decided 2026-12-16).
	Auto Hatch never runs on a paid egg.

	The equipped pets' look (rarity and tier) is published on each player
	every LOOK_EVERY seconds (setLook), so every client can draw everyone's
	pets following them: "legendary:0,common:2" (empty: none).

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
	  entitlements { has(player, name) -> boolean }
	  onHeartbeat (callback(dt)) / onPlayerLeft (callback(player))
	  setLook     (player, text) -> ()   publishes the pets' look
	  paidEggsAllowed (player) -> boolean   (optional; missing: never)
	  promptProduct   (player, key)         (optional) opens the purchase
	  rules       Pets rules (optional)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Draw = require(ReplicatedStorage.Shared.rules.Draw)
local Pets = require(ReplicatedStorage.Shared.rules.Pets)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)
local Balance = require(ReplicatedStorage.Shared.config.Balance)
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
	read positionOf: (player: Player) -> Vector3?,
	read eggAt: (index: number) -> Vector3?,
	read fuserAt: () -> Vector3?,
	read random: () -> number,
	read players: () -> { Player },
	read nameOf: (player: Player) -> string,
	read entitlements: { read has: (player: Player, entitlement: string) -> boolean },
	read onHeartbeat: (callback: (dt: number) -> ()) -> (),
	read onPlayerLeft: (callback: (player: Player) -> ()) -> (),
	read setLook: (player: Player, text: string) -> (),
	read paidEggsAllowed: ((player: Player) -> boolean)?,
	read promptProduct: ((player: Player, key: string) -> ())?,
	read rules: Pets.Rules?,
}

local Petting = {}

-- How far from an egg stand's or the Fuser's button a use still counts.
Petting.REACH = 16
Petting.LOOK_EVERY = 1
-- Rarities announced to the whole server.
Petting.ANNOUNCED = table.freeze({ mythic = true, secret = true })

function Petting.new(dependencies: Dependencies)
	-- One player's error stays with them (Phase 10.5).
	local guard = PerPlayer.new("pets", warn)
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

	local function allowedCount(count: unknown): boolean
		return type(count) == "number" and table.find(Balance.pets.opens, count) ~= nil
	end

	local function paidAllowed(player: Player): boolean
		local allowed = dependencies.paidEggsAllowed
		return allowed ~= nil and allowed(player)
	end

	-- A paid egg's stand (or the SHOP: `anywhere`): asks Roblox to open the
	-- purchase of `count` eggs.
	function feature.buyEgg(player: Player, index: number, count: number, anywhere: boolean?): boolean
		local egg = if type(index) == "number" then rules.eggAt(index) else nil
		if egg == nil or not rules.isPaidEgg(egg) or not paidAllowed(player) then
			return false
		end
		if not anywhere and not near(player, dependencies.eggAt(index)) then
			return false
		end
		local key: string? = nil
		for _, product in rules.eggProducts(egg) do
			if product.count == count then
				key = product.key
			end
		end
		local data = playerData.get(player)
		local prompt = dependencies.promptProduct
		if key == nil or data == nil or prompt == nil or Stats.petCount(data) + count > rules.inventory() then
			return false
		end
		prompt(player, key)
		return true
	end

	-- What a purchase gave each player, told after it is saved.
	local granted: { [Player]: { egg: string, pets: { any } } } = {}

	-- Draws `count` pets of a paid egg into the draft (fixed chances), as
	-- many as fit; returns how many did not.
	local function hatchPaid(player: Player, draft: any, egg: string, count: number): number
		local room = math.max(0, rules.inventory() - Stats.petCount(draft))
		local opened = math.min(count, room)
		local made = {}
		local entries = rules.eggEntries(egg)
		for _ = 1, opened do
			local species = Draw.pick(entries, dependencies.random())
			local uid = Stats.addPet(draft, species, 0, true)
			if #Stats.equippedPetsOf(draft) < Stats.petSlotsOf(draft) then
				Stats.equipPet(draft, uid)
			end
			table.insert(made, { uid = uid, species = species, tier = 0, rarity = rules.species(species).rarity })
		end
		granted[player] = { egg = egg, pets = made }
		return count - opened
	end

	-- A paid egg purchase (inside its data change, sections pets and
	-- purchases): the pets, and a credit for each one with no room. Where
	-- paid random items are not allowed (a purchase made outside the game's
	-- own button; Phase 10.5, the user's decision of 2026-12-17), nothing is
	-- drawn: every egg is kept as a credit until the policy allows it.
	function feature.grantEgg(player: Player, draft: any, egg: string, count: number)
		local kept = if paidAllowed(player) then hatchPaid(player, draft, egg, count) else count
		for _ = 1, kept do
			Stats.addCredit(draft, egg)
		end
	end

	-- After the purchase was saved: the reveal and the announcements.
	function feature.afterGrant(player: Player)
		local result = granted[player]
		granted[player] = nil
		if result == nil or #result.pets == 0 then
			return
		end
		dependencies.net.send("PetHatched", player, { egg = result.egg, pets = result.pets })
		for _, pet in result.pets do
			announce(player, pet.rarity, pet.species)
		end
	end

	-- Opens kept eggs of a paid egg (bought with a full inventory).
	function feature.useEggCredit(player: Player, egg: string): boolean
		if type(egg) ~= "string" or rules.eggCount() == 0 then
			return false
		end
		local known = false
		for index = 1, rules.eggCount() do
			if rules.eggAt(index) == egg and rules.isPaidEgg(egg) then
				known = true
			end
		end
		local data = playerData.get(player)
		-- Opening a kept egg is drawing a paid random item: only where allowed.
		if not known or data == nil or not paidAllowed(player) then
			return false
		end
		local most = 1
		for _, product in rules.eggProducts(egg) do
			most = math.max(most, product.count)
		end
		local count = math.min(Stats.creditsOf(data, egg), rules.inventory() - Stats.petCount(data), most)
		if count <= 0 then
			return false
		end
		local ok, done = pcall(playerData.update, player, function(draft: any)
			for _ = 1, count do
				assert(Stats.useCredit(draft, egg), "no credit")
			end
			assert(hatchPaid(player, draft, egg, count) == 0, "no room")
		end, { "pets", "purchases" })
		if ok and done then
			feature.afterGrant(player)
			return true
		end
		granted[player] = nil
		return false
	end

	function feature.openEgg(player: Player, index: number, count: number?): boolean
		local amount = count or 1
		local egg = if type(index) == "number" then rules.eggAt(index) else nil
		if egg ~= nil and rules.isPaidEgg(egg) then
			return feature.buyEgg(player, index, amount)
		end
		if egg == nil or not allowedCount(amount) or not near(player, dependencies.eggAt(index)) then
			return false
		end
		local data = playerData.get(player)
		local price = BigNum.mul(rules.eggPrice(egg), BigNum.fromNumber(amount))
		if data == nil or BigNum.lt(Stats.trophiesOf(data), price) or Stats.petCount(data) + amount > rules.inventory() then
			return false
		end
		local chances = Draw.chances(rules.eggEntries(egg), Stats.petLuckOf(data))
		local drawn: { string } = {}
		for _ = 1, amount do
			table.insert(drawn, Draw.pick(chances, dependencies.random()))
		end
		local made: { { uid: string, species: string, tier: number, rarity: string } } = {}
		local done = playerData.update(player, function(draft: any)
			table.clear(made)
			assert(BigNum.gte(Stats.trophiesOf(draft), price), "not enough Trophies")
			assert(Stats.petCount(draft) + amount <= rules.inventory(), "inventory full")
			Stats.setTrophies(draft, BigNum.sub(Stats.trophiesOf(draft), price))
			for _, species in drawn do
				local uid = Stats.addPet(draft, species, 0)
				if #Stats.equippedPetsOf(draft) < Stats.petSlotsOf(draft) then
					Stats.equipPet(draft, uid)
				end
				table.insert(made, { uid = uid, species = species, tier = 0, rarity = rules.species(species).rarity })
			end
		end, Stats.PET_AND_STATS_SECTIONS)
		if not done then
			return false
		end
		dependencies.net.send("PetHatched", player, { egg = egg, pets = made })
		for _, pet in made do
			announce(player, pet.rarity, pet.species)
		end
		return true
	end

	-- Auto Hatch: the stand each player is hatching at (none: off).
	local autoHatch: { [Player]: number } = {}

	-- Also tells whether Auto Hatch is owned (the client asks by turning it
	-- off once on joining).
	local function sendAutoHatch(player: Player)
		dependencies.net.send("AutoHatchState", player, {
			index = autoHatch[player],
			owned = dependencies.entitlements.has(player, "autoHatch"),
		})
	end

	function feature.setAutoHatch(player: Player, index: number): boolean
		if index == 0 then
			autoHatch[player] = nil
			sendAutoHatch(player)
			return true
		end
		if not dependencies.entitlements.has(player, "autoHatch") then
			return false
		end
		local egg = if type(index) == "number" then rules.eggAt(index) else nil
		if egg == nil or rules.isPaidEgg(egg) or not near(player, dependencies.eggAt(index)) then
			return false
		end
		autoHatch[player] = index
		sendAutoHatch(player)
		return true
	end

	function feature.autoHatchOf(player: Player): number?
		return autoHatch[player]
	end

	-- One egg for everyone hatching; those who cannot open one stop.
	function feature.autoHatchTick()
		for player, index in autoHatch do
			local opened = false
			guard.run(player, function()
				opened = feature.openEgg(player, index, 1)
			end)
			if not opened then
				autoHatch[player] = nil
				sendAutoHatch(player)
			end
		end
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
		local value = rules.sellPriceOf(pet.s, pet.t, pet.p)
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
			local wasWorn, paid = false, false
			for _, uid in chosen do
				if table.find(Stats.equippedPetsOf(draft), uid) then
					wasWorn = true
				end
				-- Made of a paid egg's pet: still worth 0 Trophies.
				paid = paid or Stats.petsOf(draft)[uid].p == true
				Stats.removePet(draft, uid)
			end
			made = Stats.addPet(draft, species, tier + 1, paid)
			if wasWorn then
				Stats.equipPet(draft, made :: string)
			end
		end, Stats.PET_SECTIONS)
		if done then
			dependencies.net.send("PetFused", player, { uid = made, species = species, tier = tier + 1 })
		end
		return done
	end

	-- "rarity:tier" of each equipped pet within the slots.
	function feature.lookOf(data: any): string
		local parts = {}
		for index, uid in Stats.equippedPetsOf(data) do
			if index > Stats.petSlotsOf(data) then
				break
			end
			local pet = Stats.petsOf(data)[uid]
			if pet and rules.hasSpecies(pet.s) then
				table.insert(parts, `{rules.species(pet.s).rarity}:{pet.t}`)
			end
		end
		return table.concat(parts, ",")
	end

	function feature.publishLooks()
		for _, player in dependencies.players() do
			guard.run(player, function()
				local data = playerData.get(player)
				if data then
					dependencies.setLook(player, feature.lookOf(data))
				end
			end)
		end
	end

	function feature.init()
		local lookWaited = 0
		dependencies.onHeartbeat(function(dt: number)
			lookWaited += dt
			if lookWaited >= Petting.LOOK_EVERY then
				lookWaited = 0
				feature.publishLooks()
			end
		end)
		dependencies.net.on("OpenEgg", function(player: Player, index: number, count: number)
			feature.openEgg(player, index, count)
		end)
		dependencies.net.on("BuyPaidEgg", function(player: Player, index: number, count: number)
			feature.buyEgg(player, index, count, true)
		end)
		dependencies.net.on("SetAutoHatch", function(player: Player, index: number)
			feature.setAutoHatch(player, index)
		end)
		local waited = 0
		dependencies.onHeartbeat(function(dt: number)
			waited += dt
			if waited >= Balance.pets.autoHatchEvery then
				waited = 0
				feature.autoHatchTick()
			end
		end)
		dependencies.onPlayerLeft(function(player: Player)
			autoHatch[player] = nil
			granted[player] = nil
		end)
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

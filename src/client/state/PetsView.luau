--!strict
--[[
	What the pet screens show, from the player's data (Phase 7). Pure, so it
	is tested without a screen; the panels only draw it.

	  PetsView.nameOf(species) -> string
	  PetsView.inventory(data) -> Inventory   the PETS panel (board 20)
	  PetsView.fusions(data) -> { Fusion }    what the Pet Fuser can make
	  PetsView.egg(data, index, status) -> Egg?   the egg card (board 21):
	      pets never had are censored, Secret never shows. A paid egg
	      (Robux, Phase 9, board 27) shows every pet by name, Secret
	      included, with its fixed chance (Roblox's rule), its own pets
	      marked exclusive, Open 1 / 3 with their products, and the eggs
	      kept for later (credits).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Balance = require(ReplicatedStorage.Shared.config.Balance)
local Draw = require(ReplicatedStorage.Shared.rules.Draw)
local Pets = require(ReplicatedStorage.Shared.rules.Pets)
local Stats = require(ReplicatedStorage.Shared.rules.Stats)

export type Pet = {
	uid: string,
	species: string,
	name: string,
	tier: number,
	rarity: string,
	multiplier: number,
	equipped: boolean,
	sellPrice: BigNum.BigNum,
}

export type Inventory = {
	pets: { Pet }, -- equipped first, then the strongest
	equipped: number,
	slots: number,
	total: number, -- the equipped pets together
	count: number,
	limit: number,
}

export type Fusion = { species: string, name: string, tier: number, count: number, into: number, multiplier: number, rarity: string }

export type EggEntry = { species: string, name: string?, rarity: string, chance: number, exclusive: boolean? } -- name nil: censored
export type Egg = {
	id: string,
	name: string,
	price: BigNum.BigNum,
	entries: { EggEntry },
	opens: { { count: number, affordable: boolean, key: string? } },
	paid: boolean?,
	credits: number?,
}

local PetsView = {}

local rules = Pets.default

function PetsView.nameOf(species: string): string
	return (Labels.pets.names :: { [string]: string })[species] or species
end

function PetsView.inventory(data: any): Inventory
	local equippedList = Stats.equippedPetsOf(data)
	local list: { Pet } = {}
	for uid, pet in Stats.petsOf(data) do
		if rules.hasSpecies(pet.s) and pet.t < rules.tierCount() then
			table.insert(list, {
				uid = uid,
				species = pet.s,
				name = PetsView.nameOf(pet.s),
				tier = pet.t,
				rarity = rules.species(pet.s).rarity,
				multiplier = rules.multiplierOf(pet.s, pet.t),
				equipped = table.find(equippedList, uid) ~= nil,
				sellPrice = rules.sellPriceOf(pet.s, pet.t, pet.p),
			})
		end
	end
	table.sort(list, function(a: Pet, b: Pet): boolean
		if a.equipped ~= b.equipped then
			return a.equipped
		end
		if a.multiplier ~= b.multiplier then
			return a.multiplier > b.multiplier
		end
		return (tonumber(a.uid) :: number) < (tonumber(b.uid) :: number)
	end)
	return {
		pets = list,
		equipped = #equippedList,
		slots = Stats.petSlotsOf(data),
		total = Stats.petsMultiplierOf(data),
		count = Stats.petCount(data),
		limit = rules.inventory(),
	}
end

function PetsView.fusions(data: any): { Fusion }
	local counts: { [string]: number } = {}
	for _, pet in Stats.petsOf(data) do
		if rules.hasSpecies(pet.s) and pet.t < rules.tierCount() - 1 then
			local key = `{pet.s}|{pet.t}`
			counts[key] = (counts[key] or 0) + 1
		end
	end
	local result: { Fusion } = {}
	for key, count in counts do
		if count >= rules.fuseCount() then
			local species, tierText = string.match(key, "^(.+)|(%d+)$")
			local tier = tonumber(tierText) :: number
			table.insert(result, {
				species = species :: string,
				name = PetsView.nameOf(species :: string),
				tier = tier,
				count = count,
				into = tier + 1,
				multiplier = rules.multiplierOf(species :: string, tier + 1),
				rarity = rules.species(species :: string).rarity,
			})
		end
	end
	table.sort(result, function(a: Fusion, b: Fusion): boolean
		return a.multiplier > b.multiplier
	end)
	return result
end

function PetsView.egg(data: any, index: number, status: string?): Egg?
	local id = rules.eggAt(index)
	if id == nil then
		return nil
	end
	if rules.isPaidEgg(id) then
		local entries: { EggEntry } = {}
		for _, entry in rules.eggEntries(id) do
			table.insert(entries, {
				species = entry.id,
				name = PetsView.nameOf(entry.id),
				rarity = entry.rarity,
				chance = entry.chance,
				exclusive = rules.isExclusive(entry.id),
			})
		end
		local room = rules.inventory() - Stats.petCount(data)
		local opens = {}
		for _, product in rules.eggProducts(id) do
			table.insert(opens, { count = product.count, key = product.key, affordable = status == "ready" and room >= product.count })
		end
		return {
			id = id,
			name = (Labels.pets.eggs :: { [string]: string })[id] or id,
			price = BigNum.ZERO,
			entries = entries,
			opens = opens,
			paid = true,
			credits = Stats.creditsOf(data, id),
		}
	end
	local chances = Draw.visible(Draw.chances(rules.eggEntries(id), Stats.petLuckOf(data)))
	local entries: { EggEntry } = {}
	for _, entry in chances do
		table.insert(entries, {
			species = entry.id,
			name = if Stats.hasSeenPet(data, entry.id) then PetsView.nameOf(entry.id) else nil,
			rarity = entry.rarity,
			chance = entry.chance,
		})
	end
	local price = rules.eggPrice(id)
	local opens = {}
	local room = rules.inventory() - Stats.petCount(data)
	for _, count in Balance.pets.opens do
		local total = BigNum.mul(price, BigNum.fromNumber(count))
		table.insert(opens, {
			count = count,
			affordable = status == "ready" and BigNum.gte(Stats.trophiesOf(data), total) and room >= count,
		})
	end
	return {
		id = id,
		name = (Labels.pets.eggs :: { [string]: string })[id] or id,
		price = price,
		entries = entries,
		opens = opens,
	}
end

return table.freeze(PetsView)

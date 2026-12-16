--!strict
--[[
	Pets and eggs (Phase 7): what each pet is worth, what each egg gives and
	costs, how equipped pets add up, fusing and selling. Pure and shared: the
	server decides with it, the client shows the same numbers. The rows are
	in Balance.pets.

	A pet the player owns is a species plus a tier (0 normal, 1 Requiem,
	2 Galaxy). `fuse` equal pets of one species and tier make one of the next
	tier.

	  Pets.default                      from Balance.pets
	  Pets.new(config, stages?) / Pets.validate(config)

	  rules.species(id) -> { rarity, multiplier, egg }   raises if unknown
	  rules.hasSpecies(id) -> boolean
	  rules.eggCount() / rules.eggAt(index) -> id?
	  rules.eggPrice(egg) -> BigNum      (a paid egg: zero, it costs Robux)
	  rules.isPaidEgg(egg) -> boolean    (Robux, Phase 9)
	  rules.eggProducts(egg) -> { { count, key } }   empty for Trophy eggs
	  rules.eggOfProduct(key) -> (egg?, count)
	  rules.isExclusive(species) -> boolean   only from a paid egg
	  rules.eggEntries(egg) -> { Draw.Entry }   for Draw.chances
	  rules.multiplierOf(species, tier) -> number
	  rules.sellPriceOf(species, tier, paid?) -> BigNum   paid: from a paid
	                                      egg, worth 0 Trophies
	  rules.total(multipliers) -> number  the equipped pets together (1 with
	                                      none): summed or multiplied, as
	                                      Balance.pets.combine says
	  rules.tierCount() -> number         3 (normal, Requiem, Galaxy)
	  rules.tierName(tier) -> string
	  rules.fuseCount() -> number
	  rules.inventory() -> number
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BigNum = require(ReplicatedStorage.Shared.core.BigNum)
local Balance = require(ReplicatedStorage.Shared.config.Balance)
local Products = require(ReplicatedStorage.Shared.config.Products)
local Draw = require(script.Parent.Draw)
local Stages = require(script.Parent.Stages)

export type Species = { rarity: string, multiplier: number, egg: string }

export type Rules = {
	read species: (id: string) -> Species,
	read hasSpecies: (id: string) -> boolean,
	read eggCount: () -> number,
	read eggAt: (index: number) -> string?,
	read eggPrice: (egg: string) -> BigNum.BigNum,
	read isPaidEgg: (egg: string) -> boolean,
	read eggProducts: (egg: string) -> { { count: number, key: string } },
	read eggOfProduct: (key: string) -> (string?, number),
	read isExclusive: (species: string) -> boolean,
	read eggEntries: (egg: string) -> { Draw.Entry },
	read multiplierOf: (species: string, tier: number) -> number,
	read sellPriceOf: (species: string, tier: number, paid: boolean?) -> BigNum.BigNum,
	read total: (multipliers: { number }) -> number,
	read tierCount: () -> number,
	read tierName: (tier: number) -> string,
	read fuseCount: () -> number,
	read inventory: () -> number,
}

local Pets = {}

local function isPositive(value: unknown): boolean
	return type(value) == "number" and value == value and value > 0 and value < math.huge
end

local function isWhole(value: unknown, minimum: number): boolean
	return isPositive(value) and (value :: number) % 1 == 0 and (value :: number) >= minimum
end

-- Returns nil if the config is valid, otherwise the reason.
function Pets.validate(config: any): string?
	if type(config) ~= "table" then
		return "pets must be a table"
	end
	if config.combine ~= "sum" and config.combine ~= "product" then
		return "combine must be \"sum\" or \"product\""
	end
	if not isWhole(config.inventory, 1) then
		return "inventory must be a whole number >= 1"
	end
	if not isWhole(config.fuse, 2) then
		return "fuse must be a whole number >= 2"
	end
	if type(config.tiers) ~= "table" or #config.tiers < 1 then
		return "tiers must be a list"
	end
	for index, tier in config.tiers do
		if type(tier) ~= "table" or type(tier.id) ~= "string" or not isPositive(tier.factor) then
			return `tier {index} needs an id and a factor > 0`
		end
	end
	local speciesSeen: { [string]: string } = {}
	for index, row in config.species or {} do
		if type(row) ~= "table" or type(row.id) ~= "string" or not string.match(row.id, "^[%w_]+$") then
			return `species {index}: id must be a short text of letters, digits or _`
		end
		if speciesSeen[row.id] then
			return `species {row.id} is listed twice`
		end
		local ok = pcall(Draw.sellFactor, row.rarity)
		if not ok then
			return `species {row.id}: unknown rarity {tostring(row.rarity)}`
		end
		if not isPositive(row.multiplier) then
			return `species {row.id}: multiplier must be a number > 0`
		end
		speciesSeen[row.id] = ""
	end
	local eggSeen: { [string]: boolean } = {}
	if type(config.eggs) ~= "table" then
		return "eggs must be a list"
	end
	local productSeen: { [string]: boolean } = {}
	-- Trophy eggs first (each pet comes from one of them), then the paid eggs
	-- (their own pets, or Trophy eggs' pets again).
	for _, paidPass in { false, true } do
		for index, egg in config.eggs do
			if type(egg) ~= "table" or type(egg.id) ~= "string" or egg.id == "" then
				return `egg {index}: id must be a text`
			end
			local paid = egg.products ~= nil
			if paid ~= paidPass then
				continue
			end
			if eggSeen[egg.id] then
				return `egg {egg.id} is listed twice`
			end
			eggSeen[egg.id] = true
			if paid then
				if egg.price ~= nil or type(egg.products) ~= "table" or #egg.products == 0 then
					return `egg {egg.id}: a paid egg has products and no price`
				end
				for _, product in egg.products do
					if type(product) ~= "table" or not isWhole(product.count, 1) or type(product.key) ~= "string" then
						return `egg {egg.id}: each product needs a count and a key`
					end
					if (Products.products :: any)[product.key] == nil then
						return `egg {egg.id}: {product.key} is not in config/Products`
					end
					if productSeen[product.key] then
						return `product {product.key} is used twice`
					end
					productSeen[product.key] = true
				end
			elseif not isWhole(egg.price, 1) then
				return `egg {egg.id}: price must be a whole Stage >= 1`
			end
			if type(egg.chances) ~= "table" then
				return `egg {egg.id}: chances must be a list`
			end
			local entries = {}
			for _, chance in egg.chances do
				local owner = if type(chance) == "table" then speciesSeen[chance.pet] else nil
				if owner == nil then
					return `egg {egg.id}: unknown pet {tostring(type(chance) == "table" and chance.pet)}`
				end
				local ownerPaid = owner ~= "" and string.sub(owner, 1, 1) == "$"
				if owner ~= "" and (not paid or ownerPaid) then
					local name = if ownerPaid then string.sub(owner, 2) else owner
					return `pet {chance.pet} is in eggs {name} and {egg.id}: a pet comes from one egg`
				end
				if owner == "" then
					speciesSeen[chance.pet] = if paid then "$" .. egg.id else egg.id
				end
				table.insert(entries, { id = chance.pet, rarity = "common", chance = chance.chance })
			end
			-- The rarities come from the species; checked again in Pets.new.
			local problem = Draw.validate(entries, paid)
			if problem then
				return `egg {egg.id}: {problem}`
			end
		end
	end
	return nil
end

function Pets.new(config: any, stages: Stages.Rules?): Rules
	local problem = Pets.validate(config)
	if problem then
		error(`Pets.new: {problem}`, 2)
	end
	local stageRules = stages or Stages.default
	local speciesById: { [string]: Species } = {}
	for _, row in config.species do
		speciesById[row.id] = { rarity = row.rarity, multiplier = row.multiplier, egg = "" }
	end
	local eggOrder: { string } = {}
	local eggPrices: { [string]: BigNum.BigNum } = {}
	local eggEntries: { [string]: { Draw.Entry } } = {}
	local eggProducts: { [string]: { { count: number, key: string } } } = {}
	local productEggs: { [string]: { egg: string, count: number } } = {}
	local exclusive: { [string]: boolean } = {}
	for _, egg in config.eggs do
		table.insert(eggOrder, egg.id)
		local paid = egg.products ~= nil
		eggPrices[egg.id] = if paid then BigNum.ZERO else stageRules.rewardOf(egg.price, 1)
		local products: { { count: number, key: string } } = {}
		for _, product in egg.products or {} do
			table.insert(products, table.freeze({ count = product.count, key = product.key }))
			productEggs[product.key] = { egg = egg.id, count = product.count }
		end
		eggProducts[egg.id] = table.freeze(products)
		local entries: { Draw.Entry } = {}
		for _, chance in egg.chances do
			local species = speciesById[chance.pet]
			if not paid then
				species.egg = egg.id
			elseif species.egg == "" or exclusive[chance.pet] then
				species.egg = egg.id
				exclusive[chance.pet] = true
			end
			table.insert(entries, { id = chance.pet, rarity = species.rarity, chance = chance.chance })
		end
		local wrong = Draw.validate(entries, paid)
		assert(wrong == nil, `Pets.new: egg {egg.id}: {wrong}`)
		eggEntries[egg.id] = entries
	end
	local tierFactors: { number } = {}
	local tierNames: { string } = {}
	for _, tier in config.tiers do
		table.insert(tierFactors, tier.factor)
		table.insert(tierNames, tier.id)
	end
	local fuse: number = config.fuse
	local combine: string = config.combine

	local function speciesOf(id: string): Species
		local species = speciesById[id]
		if not species then
			error(`Pets: unknown pet {tostring(id)}`, 3)
		end
		return species
	end

	local function checkTier(tier: number)
		if type(tier) ~= "number" or tier % 1 ~= 0 or tier < 0 or tier >= #tierFactors then
			error(`Pets: tier {tostring(tier)} is outside 0..{#tierFactors - 1}`, 3)
		end
	end

	local function eggPrice(egg: string): BigNum.BigNum
		local price = eggPrices[egg]
		if not price then
			error(`Pets: unknown egg {tostring(egg)}`, 2)
		end
		return price
	end

	return table.freeze({
		species = function(id: string): Species
			return table.clone(speciesOf(id))
		end,
		hasSpecies = function(id: string): boolean
			return speciesById[id] ~= nil
		end,
		eggCount = function(): number
			return #eggOrder
		end,
		eggAt = function(index: number): string?
			return eggOrder[index]
		end,
		eggPrice = eggPrice,
		isPaidEgg = function(egg: string): boolean
			return #(eggProducts[egg] or {}) > 0
		end,
		eggProducts = function(egg: string): { { count: number, key: string } }
			return eggProducts[egg] or {}
		end,
		eggOfProduct = function(key: string): (string?, number)
			local found = productEggs[key]
			if found then
				return found.egg, found.count
			end
			return nil, 0
		end,
		isExclusive = function(id: string): boolean
			return exclusive[id] == true
		end,
		eggEntries = function(egg: string): { Draw.Entry }
			local entries = eggEntries[egg]
			if not entries then
				error(`Pets: unknown egg {tostring(egg)}`, 2)
			end
			return entries
		end,
		multiplierOf = function(id: string, tier: number): number
			checkTier(tier)
			return speciesOf(id).multiplier * tierFactors[tier + 1]
		end,
		sellPriceOf = function(id: string, tier: number, paid: boolean?): BigNum.BigNum
			checkTier(tier)
			local species = speciesOf(id)
			if paid or exclusive[id] then
				return BigNum.ZERO
			end
			local made = fuse ^ tier -- what a fused pet was made of
			local value = BigNum.mul(eggPrice(species.egg), BigNum.fromNumber(Draw.sellFactor(species.rarity) * made))
			local plain = BigNum.toNumber(value)
			if plain < 1e15 then
				return BigNum.fromNumber(math.floor(plain + 1e-9 * plain))
			end
			return value
		end,
		total = function(multipliers: { number }): number
			if #multipliers == 0 then
				return 1
			end
			local result = if combine == "sum" then 0 else 1
			for _, multiplier in multipliers do
				result = if combine == "sum" then result + multiplier else result * multiplier
			end
			return result
		end,
		tierCount = function(): number
			return #tierFactors
		end,
		tierName = function(tier: number): string
			checkTier(tier)
			return tierNames[tier + 1]
		end,
		fuseCount = function(): number
			return fuse
		end,
		inventory = function(): number
			return config.inventory
		end,
	})
end

Pets.default = Pets.new(Balance.pets)

return table.freeze(Pets)

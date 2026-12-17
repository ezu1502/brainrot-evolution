-- Tests for pets and eggs: the rules (Shared.rules.Pets), the pets in the
-- data (Shared.rules.Stats) and the server (Server.features.Petting) with a
-- pretend world. Numbers come from Balance or from rules of the test's own.
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local shared = game:GetService("ReplicatedStorage").Shared
	local Petting = require(server.features.Petting)
	local Schema = require(server.platform.PlayerData.Schema)
	local BigNum = require(shared.core.BigNum)
	local Balance = require(shared.config.Balance)
	local Draw = require(shared.rules.Draw)
	local Pets = require(shared.rules.Pets)
	local Stats = require(shared.rules.Stats)
	local expect = t.expect

	local N = BigNum.fromNumber
	local rules = Pets.default
	local function commonOfFirst(): string
		return rules.eggEntries(rules.eggAt(1) :: string)[1].id
	end

	-- Rules ------------------------------------------------------------------------

	t.test("Balance's pets are valid; each pet comes from one egg", function()
		expect.equal(Pets.validate(Balance.pets), nil)
		expect.equal(rules.eggCount(), #Balance.pets.eggs)
		for _, egg in Balance.pets.eggs do
			local paid = rules.isPaidEgg(egg.id)
			for _, chance in egg.chances do
				if paid and not rules.isExclusive(chance.pet) then
					-- Returning: it still belongs to its Trophy egg.
					expect.falsy(rules.isPaidEgg(rules.species(chance.pet).egg))
				else
					expect.equal(rules.species(chance.pet).egg, egg.id)
				end
			end
			expect.equal(Draw.validate(rules.eggEntries(egg.id), paid), nil)
		end
	end)

	-- Paid eggs (Phase 9) ----------------------------------------------------------

	local paidIndex, paidEgg = 0, ""
	for index = 1, rules.eggCount() do
		local id = rules.eggAt(index) :: string
		if paidIndex == 0 and rules.isPaidEgg(id) then
			paidIndex, paidEgg = index, id
		end
	end

	t.test("paid eggs: products, own pets, worth 0 Trophies", function()
		expect.truthy(paidIndex > 0)
		local products = rules.eggProducts(paidEgg)
		expect.truthy(#products >= 1)
		for _, product in products do
			local egg, count = rules.eggOfProduct(product.key)
			expect.equal(egg, paidEgg)
			expect.equal(count, product.count)
		end
		expect.equal(rules.eggOfProduct("revive"), nil)
		expect.equal(#rules.eggProducts(rules.eggAt(1) :: string), 0)
		expect.truthy(BigNum.isZero(rules.eggPrice(paidEgg)))
		local exclusives, returning = 0, 0
		for _, entry in rules.eggEntries(paidEgg) do
			if rules.isExclusive(entry.id) then
				exclusives += 1
				expect.truthy(BigNum.isZero(rules.sellPriceOf(entry.id, 0)))
			else
				returning += 1
				expect.falsy(BigNum.isZero(rules.sellPriceOf(entry.id, 0)))
				expect.truthy(BigNum.isZero(rules.sellPriceOf(entry.id, 0, true))) -- from the paid egg
			end
		end
		expect.truthy(exclusives > 0 and returning > 0)
	end)

	t.test("paid eggs are checked: products, no price, one paid egg per own pet", function()
		local function withPaid(change)
			local config = table.clone(Balance.pets)
			local eggs = table.clone(config.eggs)
			local row = table.clone(eggs[paidIndex])
			change(row, eggs)
			eggs[paidIndex] = row
			config.eggs = eggs
			return Pets.validate(config)
		end
		expect.equal(withPaid(function() end), nil)
		expect.truthy(withPaid(function(row)
			row.price = 5
		end) ~= nil)
		expect.truthy(withPaid(function(row)
			row.products = { { count = 1, key = "notAProduct" } }
		end) ~= nil)
		-- Another paid egg's own pet cannot be listed again.
		expect.truthy(withPaid(function(row, eggs)
			local other = table.clone(row)
			other.id = "copyEgg"
			other.products = { { count = 1, key = "skipStage" } }
			table.insert(eggs, other)
		end) ~= nil)
	end)

	t.test("the data keeps the paid mark only as true", function()
		local data = Schema.default(1)
		local uid = Stats.addPet(data, commonOfFirst(), 0, true)
		expect.equal(Stats.petsOf(data)[uid].p, true)
		expect.equal(Schema.validate(data), nil)
		data.pets.owned[uid].p = false
		expect.equal(Schema.validate(data), "pets.owned is invalid")
	end)

	t.test("Requiem and Galaxy multiply the pet; selling gives back egg price x rarity x what it was made of", function()
		local id = Balance.pets.species[1].id
		local base = rules.multiplierOf(id, 0)
		expect.equal(rules.multiplierOf(id, 1), base * Balance.pets.tiers[2].factor)
		expect.equal(rules.multiplierOf(id, 2), base * Balance.pets.tiers[3].factor)
		local species = rules.species(id)
		local normal = BigNum.toNumber(rules.sellPriceOf(id, 0))
		local exact = BigNum.toNumber(rules.eggPrice(species.egg)) * Draw.sellFactor(species.rarity)
		expect.equal(normal, math.floor(exact + 1e-9 * exact))
		expect.near(BigNum.toNumber(rules.sellPriceOf(id, 1)), exact * 5, 1)
		expect.near(BigNum.toNumber(rules.sellPriceOf(id, 2)), exact * 25, 1)
		expect.throws(function()
			rules.multiplierOf(id, rules.tierCount())
		end)
	end)

	t.test("equipped pets add up (decided), or multiply when Balance says so", function()
		expect.equal(rules.total({}), 1)
		expect.equal(rules.total({ 2, 3 }), 5)
		local config = table.clone(Balance.pets)
		config.combine = "product"
		expect.equal(Pets.new(config).total({ 2, 3 }), 6)
		config.combine = "max"
		expect.truthy(Pets.validate(config) ~= nil)
	end)

	-- Data ----------------------------------------------------------------------------

	t.test("pets multiply the click, only those in slots", function()
		local data = Schema.default(1)
		local without = Stats.clickGain(data)
		local id = Balance.pets.species[2].id
		local uid = Stats.addPet(data, id, 0)
		expect.truthy(BigNum.eq(Stats.clickGain(data), without)) -- not equipped
		Stats.equipPet(data, uid)
		expect.equal(Stats.petsMultiplierOf(data), rules.multiplierOf(id, 0))
		expect.truthy(BigNum.eq(Stats.clickGain(data), BigNum.mul(without, N(rules.multiplierOf(id, 0)))))
		-- A second one beyond the single slot does not count.
		local other = Stats.addPet(data, id, 1)
		table.insert(data.pets.equipped, other)
		expect.equal(Stats.petsMultiplierOf(data), rules.multiplierOf(id, 0))
		expect.equal(Schema.validate(data), nil)
	end)

	-- Server --------------------------------------------------------------------------

	local PLAYER = { Name = "Tester", DisplayName = "Ezu" }
	local OTHER = { Name = "Other", DisplayName = "Other" }

	-- Egg stand N at (N * 20, 0, 0); the Fuser at (0, 0, 50).
	local function setup(trophies, options)
		options = options or {}
		local env = {
			data = Schema.default(1),
			otherData = Schema.default(2),
			ready = true,
			sent = {},
			handlers = {},
			position = Vector3.new(20, 0, 0),
			roll = options.roll or 0,
			sections = {},
		}
		Stats.setTrophies(env.data, trophies or BigNum.ZERO)
		env.feature = Petting.new({
			net = {
				on = function(name, handler)
					env.handlers[name] = handler
				end,
				send = function(name, player, payload)
					table.insert(env.sent, { name = name, player = player, payload = payload })
				end,
			},
			playerData = {
				get = function(player)
					if not env.ready then
						return nil
					end
					return if player == OTHER then env.otherData else env.data
				end,
				update = function(_player, mutator, sections)
					if not env.ready then
						return false
					end
					table.insert(env.sections, table.concat(sections or {}, ","))
					-- A deep copy, so a refused update changes nothing.
					local draft = Schema.default(1)
					local function copy(value)
						if type(value) ~= "table" then
							return value
						end
						local result = {}
						for k, v in value do
							result[k] = copy(v)
						end
						return result
					end
					draft = copy(env.data)
					mutator(draft)
					env.data = draft
					return true
				end,
			},
			positionOf = function()
				return env.position
			end,
			eggAt = function(index)
				return if rules.eggAt(index) then Vector3.new(index * 20, 0, 0) else nil
			end,
			fuserAt = function()
				return if options.noFuser then nil else Vector3.new(0, 0, 50)
			end,
			random = function()
				return env.roll
			end,
			players = function()
				return { PLAYER, OTHER } :: any
			end,
			nameOf = function(player)
				return player.DisplayName
			end,
			entitlements = {
				has = function(_player, name)
					return name == "autoHatch" and not options.noAutoHatch
				end,
			},
			onHeartbeat = function(callback)
				env.beats = env.beats or {}
				table.insert(env.beats, callback)
				env.heartbeat = function(dt)
					for _, beat in env.beats do
						beat(dt)
					end
				end
			end,
			onPlayerLeft = function(callback)
				env.left = callback
			end,
			setLook = function(player, text)
				env.looks = env.looks or {}
				env.looks[player] = text
			end,
			paidEggsAllowed = function()
				return options.paidAllowed == true
			end,
			promptProduct = function(_player, key)
				env.prompts = env.prompts or {}
				table.insert(env.prompts, key)
			end,
		})
		env.feature.init()
		return env
	end

	local function sentTo(env, name, player)
		local list = {}
		for _, message in env.sent do
			if message.name == name and message.player == player then
				table.insert(list, message.payload)
			end
		end
		return list
	end

	local egg1 = rules.eggAt(1) :: string
	local commonOf1 = rules.eggEntries(egg1)[1].id
	local paidSpot = Vector3.new(paidIndex * 20, 0, 0)

	t.test("a paid egg's stand opens the purchase: allowed, near, room, a sold count", function()
		local env = setup(N(0), { paidAllowed = true })
		env.position = paidSpot
		local products = rules.eggProducts(paidEgg)
		expect.truthy(env.feature.openEgg(PLAYER :: any, paidIndex, products[1].count))
		expect.equal(env.prompts[1], products[1].key)
		expect.equal(Stats.petCount(env.data), 0) -- nothing given before paying
		expect.falsy(env.feature.openEgg(PLAYER :: any, paidIndex, 10)) -- not sold
		env.position = Vector3.new(20, 0, 0)
		expect.falsy(env.feature.openEgg(PLAYER :: any, paidIndex, 1)) -- far
		env.position = paidSpot
		for _ = 1, rules.inventory() do
			Stats.addPet(env.data, commonOf1, 0)
		end
		expect.falsy(env.feature.openEgg(PLAYER :: any, paidIndex, 1)) -- no room
		local restricted = setup(N(0))
		restricted.position = paidSpot
		expect.falsy(restricted.feature.openEgg(PLAYER :: any, paidIndex, 1)) -- PolicyService
		expect.equal(restricted.prompts, nil)
		-- Auto Hatch never runs on a paid egg.
		expect.falsy(env.feature.setAutoHatch(PLAYER :: any, paidIndex))
	end)

	t.test("the SHOP opens a paid egg's purchase from anywhere, with the same checks", function()
		local env = setup(N(0), { paidAllowed = true })
		env.position = Vector3.new(0, 0, 9999) -- far from every stand
		local products = rules.eggProducts(paidEgg)
		env.handlers.BuyPaidEgg(PLAYER, paidIndex, products[1].count)
		expect.equal(env.prompts[1], products[1].key)
		expect.falsy(env.feature.buyEgg(PLAYER :: any, 1, 1, true)) -- a Trophy egg
		expect.falsy(env.feature.buyEgg(PLAYER :: any, paidIndex, 10, true)) -- not sold
		expect.falsy(env.feature.openEgg(PLAYER :: any, paidIndex, 1)) -- the stand's way needs to be near
		local restricted = setup(N(0))
		restricted.handlers.BuyPaidEgg(PLAYER, paidIndex, 1)
		expect.equal(restricted.prompts, nil) -- PolicyService
	end)

	t.test("a paid egg purchase gives marked pets with fixed chances; no room: credits", function()
		local env = setup(N(0), { paidAllowed = true, roll = 0.999999 })
		env.data.pets.owned = {}
		for _ = 1, rules.inventory() - 1 do
			Stats.addPet(env.data, commonOf1, 0)
		end
		env.feature.grantEgg(PLAYER :: any, env.data, paidEgg, 3)
		expect.equal(Stats.petCount(env.data), rules.inventory())
		expect.equal(Stats.creditsOf(env.data, paidEgg), 2)
		local entries = rules.eggEntries(paidEgg)
		local last = entries[#entries].id -- the top roll lands on the last entry
		local found = nil
		for uid, pet in Stats.petsOf(env.data) do
			if pet.s == last then
				found = uid
				expect.equal(pet.p, true)
			end
		end
		expect.truthy(found)
		env.feature.afterGrant(PLAYER :: any)
		local hatched = sentTo(env, "PetHatched", PLAYER)[1]
		expect.equal(hatched.egg, paidEgg)
		expect.equal(#hatched.pets, 1)
		-- Sold: 0 Trophies.
		expect.truthy(env.feature.sell(PLAYER :: any, found :: string))
		expect.truthy(BigNum.isZero(Stats.trophiesOf(env.data)))
		expect.equal(Schema.validate(env.data), nil)
		-- The kept eggs open when there is room, up to the largest purchase.
		Stats.removePet(env.data, next(Stats.petsOf(env.data)) :: string)
		Stats.removePet(env.data, next(Stats.petsOf(env.data)) :: string)
		expect.truthy(env.feature.useEggCredit(PLAYER :: any, paidEgg))
		expect.equal(Stats.creditsOf(env.data, paidEgg), 0)
		expect.equal(#sentTo(env, "PetHatched", PLAYER), 2)
		expect.falsy(env.feature.useEggCredit(PLAYER :: any, paidEgg)) -- none left
		expect.falsy(env.feature.useEggCredit(PLAYER :: any, egg1)) -- a Trophy egg
	end)

	t.test("where paid random items are not allowed, a purchase is kept as credits, not opened (Phase 10.5)", function()
		local options = { paidAllowed = false }
		local env = setup(N(0), options)
		env.feature.grantEgg(PLAYER :: any, env.data, paidEgg, 3)
		expect.equal(Stats.petCount(env.data), 0) -- nothing drawn
		expect.equal(Stats.creditsOf(env.data, paidEgg), 3)
		env.feature.afterGrant(PLAYER :: any)
		expect.equal(#sentTo(env, "PetHatched", PLAYER), 0)
		expect.falsy(env.feature.useEggCredit(PLAYER :: any, paidEgg)) -- still not allowed
		expect.equal(Stats.creditsOf(env.data, paidEgg), 3)
		-- Once the policy allows it, the kept eggs open.
		options.paidAllowed = true
		expect.truthy(env.feature.useEggCredit(PLAYER :: any, paidEgg))
		expect.truthy(Stats.petCount(env.data) > 0)
		expect.equal(Schema.validate(env.data), nil)
	end)

	t.test("a pet fused from paid egg pets stays worth 0 Trophies", function()
		local env = setup(N(0), { paidAllowed = true })
		env.position = Vector3.new(0, 0, 50)
		local returning = nil
		for _, entry in rules.eggEntries(paidEgg) do
			if not rules.isExclusive(entry.id) then
				returning = entry.id
			end
		end
		Stats.addPet(env.data, returning :: string, 0, true)
		for _ = 2, rules.fuseCount() do
			Stats.addPet(env.data, returning :: string, 0)
		end
		expect.truthy(env.feature.fuse(PLAYER :: any, returning :: string, 0))
		local uid, pet = next(Stats.petsOf(env.data))
		expect.equal((pet :: any).p, true)
		expect.truthy(env.feature.sell(PLAYER :: any, uid :: string))
		expect.truthy(BigNum.isZero(Stats.trophiesOf(env.data)))
	end)

	t.test("opening an egg takes its price, adds the pet drawn and equips it in a free slot", function()
		local price = rules.eggPrice(egg1)
		local env = setup(BigNum.add(price, N(3)))
		expect.truthy(env.feature.openEgg(PLAYER :: any, 1))
		expect.truthy(BigNum.eq(Stats.trophiesOf(env.data), N(3)))
		expect.equal(Stats.petCount(env.data), 1)
		local hatched = sentTo(env, "PetHatched", PLAYER)[1]
		expect.equal(hatched.egg, egg1)
		expect.equal(#hatched.pets, 1)
		expect.equal(hatched.pets[1].species, commonOf1) -- roll 0: the first entry
		expect.equal(Stats.equippedPetsOf(env.data)[1], hatched.pets[1].uid)
		expect.truthy(Stats.hasSeenPet(env.data, commonOf1))
		expect.equal(env.sections[1], "pets,stats")
		-- Not a Mythic: nobody is told.
		expect.equal(#sentTo(env, "LuckyRoll", OTHER), 0)
	end)

	t.test("no egg without the Trophies, far from the stand, or with a full inventory", function()
		local env = setup(BigNum.sub(rules.eggPrice(egg1), N(1)))
		expect.falsy(env.feature.openEgg(PLAYER :: any, 1))
		Stats.setTrophies(env.data, BigNum.new(1, 30))
		env.position = Vector3.new(20, 0, Petting.REACH + 1)
		expect.falsy(env.feature.openEgg(PLAYER :: any, 1))
		env.position = Vector3.new(20, 0, 0)
		expect.falsy(env.feature.openEgg(PLAYER :: any, 2)) -- standing at stand 1
		expect.falsy(env.feature.openEgg(PLAYER :: any, rules.eggCount() + 1))
		for _ = 1, rules.inventory() do
			Stats.addPet(env.data, commonOf1, 0)
		end
		expect.falsy(env.feature.openEgg(PLAYER :: any, 1))
		expect.equal(Stats.petCount(env.data), rules.inventory())
	end)

	t.test("a Mythic is announced with its name; a Secret without; settings can turn it off", function()
		local chances = Draw.chances(rules.eggEntries(egg1), 1)
		local secretAt, mythicAt = 0, 0
		local reached = 0
		for _, entry in chances do
			if entry.rarity == "mythic" then
				mythicAt = (reached + entry.chance / 2) / 100
			elseif entry.rarity == "secret" then
				secretAt = (reached + entry.chance / 2) / 100
			end
			reached += entry.chance
		end
		local env = setup(BigNum.new(1, 30), { roll = mythicAt })
		env.feature.openEgg(PLAYER :: any, 1)
		local told = sentTo(env, "LuckyRoll", OTHER)[1]
		expect.equal(told.name, "Ezu")
		expect.equal(told.rarity, "mythic")
		expect.truthy(told.item ~= nil)
		env.roll = secretAt
		env.otherData.settings.announcements = false
		env.feature.openEgg(PLAYER :: any, 1)
		expect.equal(#sentTo(env, "LuckyRoll", OTHER), 1) -- turned off
		local mine = sentTo(env, "LuckyRoll", PLAYER)
		expect.equal(mine[#mine].rarity, "secret")
		expect.equal(mine[#mine].item, nil) -- a Secret stays secret
	end)

	t.test("equip needs a free slot; unequip; equip best picks the strongest", function()
		local env = setup()
		local weak = Stats.addPet(env.data, commonOf1, 0)
		local strong = Stats.addPet(env.data, commonOf1, 2)
		expect.truthy(env.feature.equip(PLAYER :: any, weak))
		expect.falsy(env.feature.equip(PLAYER :: any, strong)) -- one slot
		expect.falsy(env.feature.equip(PLAYER :: any, "999"))
		expect.truthy(env.feature.unequip(PLAYER :: any, weak))
		expect.falsy(env.feature.unequip(PLAYER :: any, weak))
		expect.truthy(env.feature.equipBest(PLAYER :: any))
		expect.equal(table.concat(Stats.equippedPetsOf(env.data), ","), strong)
		expect.equal(env.sections[#env.sections], "pets")
	end)

	t.test("selling gives back its price and removes it, even equipped", function()
		local env = setup()
		local uid = Stats.addPet(env.data, commonOf1, 1)
		Stats.equipPet(env.data, uid)
		expect.truthy(env.feature.sell(PLAYER :: any, uid))
		expect.truthy(BigNum.eq(Stats.trophiesOf(env.data), rules.sellPriceOf(commonOf1, 1)))
		expect.equal(Stats.petCount(env.data), 0)
		expect.equal(#Stats.equippedPetsOf(env.data), 0)
		expect.falsy(env.feature.sell(PLAYER :: any, uid))
	end)

	t.test("fusing: 5 equal pets become the next tier at the Fuser, unequipped ones first", function()
		local env = setup()
		env.position = Vector3.new(0, 0, 50)
		local uids = {}
		for _ = 1, rules.fuseCount() + 1 do
			table.insert(uids, Stats.addPet(env.data, commonOf1, 0))
		end
		Stats.equipPet(env.data, uids[1])
		expect.truthy(env.feature.fuse(PLAYER :: any, commonOf1, 0))
		-- The equipped one was kept (5 unequipped were enough).
		expect.equal(Stats.petCount(env.data), 2)
		expect.truthy(Stats.petsOf(env.data)[uids[1]] ~= nil)
		local fused = sentTo(env, "PetFused", PLAYER)[1]
		expect.equal(Stats.petsOf(env.data)[fused.uid].t, 1)
		-- Not enough left; and a Galaxy cannot be fused.
		expect.falsy(env.feature.fuse(PLAYER :: any, commonOf1, 0))
		expect.falsy(env.feature.fuse(PLAYER :: any, commonOf1, rules.tierCount() - 1))
	end)

	t.test("an equipped pet used in a fusion passes its slot to the new one", function()
		local env = setup()
		env.position = Vector3.new(0, 0, 50)
		local uids = {}
		for _ = 1, rules.fuseCount() do
			table.insert(uids, Stats.addPet(env.data, commonOf1, 0))
		end
		Stats.equipPet(env.data, uids[3])
		expect.truthy(env.feature.fuse(PLAYER :: any, commonOf1, 0))
		local fused = sentTo(env, "PetFused", PLAYER)[1]
		expect.equal(table.concat(Stats.equippedPetsOf(env.data), ","), fused.uid)
	end)

	t.test("no fusing away from the Fuser, or before it exists", function()
		local env = setup(nil, { noFuser = true })
		env.position = Vector3.new(0, 0, 50)
		for _ = 1, rules.fuseCount() do
			Stats.addPet(env.data, commonOf1, 0)
		end
		expect.falsy(env.feature.fuse(PLAYER :: any, commonOf1, 0))
		local near = setup()
		near.data = env.data
		near.position = Vector3.new(0, 0, 50 + Petting.REACH + 1)
		expect.falsy(near.feature.fuse(PLAYER :: any, commonOf1, 0))
	end)

	t.test("Open 3 and Open 10 charge and give that many; other counts are refused", function()
		local price = rules.eggPrice(egg1)
		local env = setup(BigNum.mul(price, N(13)))
		expect.truthy(env.feature.openEgg(PLAYER :: any, 1, 3))
		expect.equal(Stats.petCount(env.data), 3)
		expect.truthy(env.feature.openEgg(PLAYER :: any, 1, 10))
		expect.equal(Stats.petCount(env.data), 13)
		expect.truthy(BigNum.isZero(Stats.trophiesOf(env.data)))
		expect.equal(#sentTo(env, "PetHatched", PLAYER)[2].pets, 10)
		Stats.setTrophies(env.data, BigNum.new(1, 30))
		expect.falsy(env.feature.openEgg(PLAYER :: any, 1, 2))
		-- Room for all or none.
		for _ = Stats.petCount(env.data) + 1, rules.inventory() - 2 do
			Stats.addPet(env.data, commonOf1, 0)
		end
		expect.falsy(env.feature.openEgg(PLAYER :: any, 1, 3))
		expect.truthy(env.feature.openEgg(PLAYER :: any, 1, 1))
	end)

	t.test("a sold pet stays seen", function()
		local env = setup()
		local uid = Stats.addPet(env.data, commonOf1, 0)
		env.feature.sell(PLAYER :: any, uid)
		expect.truthy(Stats.hasSeenPet(env.data, commonOf1))
		expect.falsy(Stats.hasSeenPet(env.data, rules.eggEntries(egg1)[2].id))
	end)

	t.test("Auto Hatch opens one egg per beat near the stand, and stops when it cannot", function()
		local price = rules.eggPrice(egg1)
		local env = setup(BigNum.mul(price, N(2)))
		expect.truthy(env.feature.setAutoHatch(PLAYER :: any, 1))
		expect.equal(sentTo(env, "AutoHatchState", PLAYER)[1].index, 1)
		env.heartbeat(Balance.pets.autoHatchEvery)
		env.heartbeat(Balance.pets.autoHatchEvery)
		expect.equal(Stats.petCount(env.data), 2)
		env.heartbeat(Balance.pets.autoHatchEvery) -- no Trophies left: stops
		expect.equal(env.feature.autoHatchOf(PLAYER :: any), nil)
		local states = sentTo(env, "AutoHatchState", PLAYER)
		expect.equal(states[#states].index, nil)
	end)

	t.test("Auto Hatch: paid, near the stand, off with 0 and when leaving", function()
		local env = setup(BigNum.new(1, 30), { noAutoHatch = true })
		expect.falsy(env.feature.setAutoHatch(PLAYER :: any, 1))
		local paid = setup(BigNum.new(1, 30))
		paid.position = Vector3.new(500, 0, 0)
		expect.falsy(paid.feature.setAutoHatch(PLAYER :: any, 1))
		paid.position = Vector3.new(20, 0, 0)
		expect.truthy(paid.feature.setAutoHatch(PLAYER :: any, 1))
		expect.truthy(paid.feature.setAutoHatch(PLAYER :: any, 0))
		expect.equal(paid.feature.autoHatchOf(PLAYER :: any), nil)
		paid.feature.setAutoHatch(PLAYER :: any, 1)
		paid.left(PLAYER)
		expect.equal(paid.feature.autoHatchOf(PLAYER :: any), nil)
		-- Walking away stops it at the next beat.
		paid.feature.setAutoHatch(PLAYER :: any, 1)
		paid.position = Vector3.new(500, 0, 0)
		paid.heartbeat(Balance.pets.autoHatchEvery)
		expect.equal(paid.feature.autoHatchOf(PLAYER :: any), nil)
	end)

	t.test("the equipped pets' look is published for everyone to draw", function()
		local env = setup()
		local uid = Stats.addPet(env.data, commonOf1, 2)
		Stats.equipPet(env.data, uid)
		env.heartbeat(Petting.LOOK_EVERY)
		expect.equal(env.looks[PLAYER], rules.species(commonOf1).rarity .. ":2")
		Stats.unequipPet(env.data, uid)
		expect.equal(env.feature.lookOf(env.data), "")
	end)

	t.test("the map's Pet Fuser is found", function()
		local WorldEggs = require(server.platform.WorldEggs)
		local root = Instance.new("Folder")
		root.Parent = game:GetService("ServerStorage")
		expect.equal(WorldEggs.fuser(root), nil)
		local model = Instance.new("Model")
		model:AddTag("PetFuser")
		local part = Instance.new("Part")
		part.Name = "Prompt"
		part.Parent = model
		model.Parent = root
		expect.equal(WorldEggs.fuser(root), part)
		root:Destroy()
	end)

	t.test("the remotes go to the feature", function()
		local env = setup(BigNum.new(1, 30))
		env.handlers.OpenEgg(PLAYER, 1, 3)
		expect.equal(Stats.petCount(env.data), 3)
		env.handlers.SetAutoHatch(PLAYER, 1)
		expect.equal(env.feature.autoHatchOf(PLAYER :: any), 1)
		env.handlers.SetAutoHatch(PLAYER, 0)
		for uid in table.clone(Stats.petsOf(env.data)) do
			Stats.removePet(env.data, uid)
		end
		local uid = Stats.addPet(env.data, commonOf1, 0)
		env.handlers.PetEquip(PLAYER, uid)
		expect.equal(Stats.equippedPetsOf(env.data)[1], uid)
		env.handlers.PetUnequip(PLAYER, uid)
		expect.equal(#Stats.equippedPetsOf(env.data), 0)
		env.handlers.PetEquipBest(PLAYER)
		expect.equal(Stats.equippedPetsOf(env.data)[1], uid)
		env.handlers.PetSell(PLAYER, uid)
		expect.equal(Stats.petCount(env.data), 0)
	end)
end

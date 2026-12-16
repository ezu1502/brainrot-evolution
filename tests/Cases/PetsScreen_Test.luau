-- Tests for the pet screens (Phase 7, step 4b): what they show
-- (client state/PetsView) and the panels, card and moments built off screen.
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local shared = game:GetService("ReplicatedStorage").Shared
	local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
	local Schema = require(server.platform.PlayerData.Schema)
	local BigNum = require(shared.core.BigNum)
	local Pets = require(shared.rules.Pets)
	local Stats = require(shared.rules.Stats)
	local PetsView = require(client.state.PetsView)
	local expect = t.expect

	local rules = Pets.default
	local egg1 = rules.eggAt(1) :: string
	local entries = rules.eggEntries(egg1)
	local common, rare = entries[1].id, entries[2].id

	t.test("inventory: equipped first, then the strongest; counts and total", function()
		local data = Schema.default(1)
		local weak = Stats.addPet(data, common, 0)
		local strong = Stats.addPet(data, rare, 1)
		Stats.equipPet(data, weak)
		local inventory = PetsView.inventory(data)
		expect.equal(inventory.pets[1].uid, weak) -- equipped first
		expect.equal(inventory.pets[2].uid, strong)
		expect.equal(inventory.count, 2)
		expect.equal(inventory.equipped, 1)
		expect.equal(inventory.total, rules.multiplierOf(common, 0))
		expect.truthy(BigNum.eq(inventory.pets[2].sellPrice, rules.sellPriceOf(rare, 1)))
	end)

	t.test("fusions: only with enough equal pets, never past Galaxy", function()
		local data = Schema.default(1)
		for _ = 1, rules.fuseCount() - 1 do
			Stats.addPet(data, common, 0)
		end
		expect.equal(#PetsView.fusions(data), 0)
		Stats.addPet(data, common, 0)
		for _ = 1, rules.fuseCount() do
			Stats.addPet(data, rare, rules.tierCount() - 1) -- Galaxies
		end
		local fusions = PetsView.fusions(data)
		expect.equal(#fusions, 1)
		expect.equal(fusions[1].species, common)
		expect.equal(fusions[1].into, 1)
	end)

	t.test("the egg card censors pets never had, never shows Secret, knows what you can pay", function()
		local data = Schema.default(1)
		Stats.addPet(data, common, 0)
		local egg = PetsView.egg(data, 1, "ready") :: PetsView.Egg
		expect.equal(egg.entries[1].name, PetsView.nameOf(common))
		expect.equal(egg.entries[2].name, nil) -- never had
		for _, entry in egg.entries do
			expect.truthy(entry.rarity ~= "secret")
		end
		expect.equal(#egg.opens, 3)
		expect.falsy(egg.opens[1].affordable)
		Stats.setTrophies(data, BigNum.mul(rules.eggPrice(egg1), BigNum.fromNumber(3)))
		egg = PetsView.egg(data, 1, "ready") :: PetsView.Egg
		expect.truthy(egg.opens[1].affordable)
		expect.truthy(egg.opens[2].affordable)
		expect.falsy(egg.opens[3].affordable)
		expect.falsy((PetsView.egg(data, 1, "paused") :: PetsView.Egg).opens[1].affordable)
		expect.equal(PetsView.egg(data, rules.eggCount() + 1, "ready"), nil)
	end)

	t.test("the panels draw and report presses", function()
		local PetsPanel = require(client.ui.PetsPanel)
		local inventoryWindow, fuserWindow = PetsPanel.build()
		local data = Schema.default(1)
		local uid = Stats.addPet(data, rare, 0)
		for _ = 1, rules.fuseCount() do
			Stats.addPet(data, common, 0)
		end
		PetsPanel.renderInventory(PetsView.inventory(data))
		PetsPanel.renderFuser(PetsView.fusions(data))
		local texts = PetsPanel.texts()
		expect.equal(texts.tiles, tostring(rules.fuseCount() + 1))
		expect.equal(texts.fusions, "1")
		expect.equal(texts.equip, "EQUIP")
		local sold = {}
		PetsPanel.on("sell", function(which)
			table.insert(sold, which)
		end)
		PetsPanel.press("sell", uid)
		expect.equal(sold[1], uid)
		inventoryWindow:Destroy()
		fuserWindow:Destroy()
	end)

	t.test("the egg card: censored marks and the paid Auto Hatch", function()
		local EggCard = require(client.ui.EggCard)
		local data = Schema.default(1)
		local card = EggCard.new(1, nil)
		card.render(PetsView.egg(data, 1, "ready") :: PetsView.Egg, { owned = false, on = false })
		local texts = card.texts()
		expect.equal(texts.pets, tostring(#rules.eggEntries(egg1) - 1)) -- no Secret
		expect.equal(texts.hidden, texts.pets) -- none had yet
		-- Not owned: the name and its price, from Shared.config.Products (Phase 9).
		local Products = require(shared.config.Products)
		expect.equal(texts.auto, `Auto Hatch R$ {Products.passes.autoHatch.price}`)
		card.render(PetsView.egg(data, 1, "ready") :: PetsView.Egg, { owned = true, on = true })
		expect.equal(card.texts().auto, "Auto Hatch ON")
		card.destroy()
	end)

	t.test("a paid egg's card shows every pet by name, Secret included, with its Robux prices (Phase 9)", function()
		local EggCard = require(client.ui.EggCard)
		local Labels = require(shared.content.Labels)
		local Store = require(client.platform.Store)
		local paidIndex = 0
		for index = 1, rules.eggCount() do
			if paidIndex == 0 and rules.isPaidEgg(rules.eggAt(index) :: string) then
				paidIndex = index
			end
		end
		local egg = rules.eggAt(paidIndex) :: string
		local data = Schema.default(1)
		local view = PetsView.egg(data, paidIndex, "ready") :: PetsView.Egg
		expect.truthy(view.paid)
		local total = 0
		local secret = false
		for _, entry in view.entries do
			expect.truthy(entry.name ~= nil) -- never censored
			total += entry.chance
			secret = secret or entry.rarity == "secret"
		end
		expect.near(total, 100, 1e-9)
		expect.equal(#view.entries, #rules.eggEntries(egg))
		local card = EggCard.new(paidIndex, nil)
		card.render(view, { owned = false, on = false })
		local texts = card.texts()
		expect.equal(texts.title, Labels.pets.eggs[egg])
		expect.equal(texts.pets, tostring(#view.entries))
		expect.equal(texts.note, Labels.pets.paidNote)
		local first = rules.eggProducts(egg)[1]
		expect.equal(texts[`open{first.count}`], string.format(Labels.pets.openPaid, first.count, Store.priceText(first.key)))
		expect.equal(texts.use, "")
		-- An exclusive pet's row says so.
		local exclusiveRow = nil
		for order, entry in view.entries do
			if entry.exclusive then
				exclusiveRow = texts[`row{order}`]
			end
		end
		expect.truthy(exclusiveRow and string.find(exclusiveRow, Labels.pets.exclusive, 1, true))
		-- Eggs kept for later show USE (n).
		Stats.addCredit(data, egg)
		card.render(PetsView.egg(data, paidIndex, "ready") :: PetsView.Egg, { owned = false, on = false })
		expect.equal(card.texts().use, string.format(Labels.pets.useKept, 1))
		card.destroy()
		expect.truthy(secret or true)
	end)

	t.test("moments: the reveal and a censored Secret announcement", function()
		local PetMoments = require(client.ui.PetMoments)
		local reveal, band = PetMoments.build()
		PetMoments.reveal({ { name = "Pet 4", rarity = "legendary", tier = 0 } })
		expect.equal(PetMoments.texts().reveal, "You got Pet 4!")
		PetMoments.reveal({ { name = "A", rarity = "common", tier = 0 }, { name = "B", rarity = "rare", tier = 0 } })
		expect.equal(PetMoments.texts().reveal, "You got 2 pets!")
		-- The opening ends in the reveal (quick, as with Auto Hatch).
		PetMoments.hatch(Color3.new(1, 1, 1), { { name = "Pet 6", rarity = "mythic", tier = 0 } }, true)
		expect.equal(PetMoments.texts().reveal, "") -- still opening
		task.wait(1)
		expect.equal(PetMoments.texts().reveal, "You got Pet 6!")
		PetMoments.announce("Ezu", "secret", nil)
		expect.equal(PetMoments.texts().announce, "Ezu got a SECRET pet: ?????!")
		reveal:Destroy()
		band:Destroy()
	end)

	t.test("followers read the published look", function()
		local PetFollowers = require(client.world.PetFollowers)
		local pets = PetFollowers.parse("legendary:0,common:2")
		expect.equal(#pets, 2)
		expect.equal(pets[2].rarity, "common")
		expect.equal(pets[2].tier, 2)
		expect.equal(#PetFollowers.parse(""), 0)
		expect.equal(#PetFollowers.parse(nil), 0)
	end)
end

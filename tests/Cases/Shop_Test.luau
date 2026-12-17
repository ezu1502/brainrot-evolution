-- Tests for the SHOP (Phase 9, step 5b): the Trophy part's rules
-- (Shared.rules.Shop), the server (Server.features.Shopping), what the panel
-- shows (client state/ShopView) and the panel built off screen.
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local shared = game:GetService("ReplicatedStorage").Shared
	local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
	local Shopping = require(server.features.Shopping)
	local Schema = require(server.platform.PlayerData.Schema)
	local BigNum = require(shared.core.BigNum)
	local NumberFormat = require(shared.core.NumberFormat)
	local Balance = require(shared.config.Balance)
	local Products = require(shared.config.Products)
	local Labels = require(shared.content.Labels)
	local Pets = require(shared.rules.Pets)
	local Rewards = require(shared.rules.Rewards)
	local Shop = require(shared.rules.Shop)
	local Stats = require(shared.rules.Stats)
	local Trails = require(shared.rules.Trails)
	local ShopView = require(client.state.ShopView)
	local expect = t.expect

	local rules = Shop.default
	local first = rules.potions()[1]

	-- Rules ----------------------------------------------------------------------

	t.test("Balance's shop is valid; a potion's price follows the best Stage", function()
		expect.equal(Shop.validate(Balance.shop), nil)
		expect.equal(#rules.potions(), #Balance.shop.potions)
		for _, potion in rules.potions() do
			for _, best in { 0, 1, 12, 40 } do
				expect.truthy(BigNum.eq(rules.priceOf(potion.kind, best), Rewards.default.trophiesOf({ trophies = potion.price }, best)))
			end
			expect.truthy(BigNum.gt(rules.priceOf(potion.kind, 30), rules.priceOf(potion.kind, 5)))
		end
		expect.equal(rules.potion("nope"), nil)
		expect.throws(function()
			rules.priceOf("nope", 1)
		end)
		local function with(row)
			return Shop.validate({ potions = { row } })
		end
		expect.truthy(with({ kind = "nope", seconds = 600, price = 3 }) ~= nil)
		expect.truthy(with({ kind = "power", seconds = 0, price = 3 }) ~= nil)
		expect.truthy(with({ kind = "power", seconds = 600, price = 0 }) ~= nil)
		expect.truthy(Shop.validate({ potions = { { kind = "power", seconds = 60, price = 1 }, { kind = "power", seconds = 60, price = 1 } } }) ~= nil)
	end)

	-- Server -----------------------------------------------------------------------

	local PLAYER = { Name = "Tester" }

	local function setup(trophies, best)
		local env = { data = Schema.default(1), ready = true, sent = {}, handlers = {}, sections = {} }
		Stats.setTrophies(env.data, trophies)
		Stats.setHighestStageCleared(env.data, best or 0)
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
		env.feature = Shopping.new({
			net = {
				on = function(name, handler)
					env.handlers[name] = handler
				end,
				send = function(name, player, payload)
					table.insert(env.sent, { name = name, player = player, payload = payload })
				end,
			},
			playerData = {
				get = function()
					return if env.ready then env.data else nil
				end,
				update = function(_player, mutator, sections)
					table.insert(env.sections, table.concat(sections or {}, ","))
					local draft = copy(env.data)
					mutator(draft)
					env.data = draft
					return true
				end,
			},
		})
		env.feature.init()
		return env
	end

	t.test("a potion takes its price in Trophies and adds its time", function()
		local price = rules.priceOf(first.kind, 12)
		local env = setup(BigNum.add(price, BigNum.fromNumber(7)), 12)
		expect.truthy(env.feature.buyPotion(PLAYER :: any, first.kind))
		expect.truthy(BigNum.eq(Stats.trophiesOf(env.data), BigNum.fromNumber(7)))
		expect.equal(Stats.potionSecondsOf(env.data, first.kind), first.seconds)
		expect.equal(env.sections[1], "stats,potions")
		expect.equal(env.sent[1].name, "PotionGranted")
		expect.equal(env.sent[1].payload.kind, first.kind)
		expect.equal(env.sent[1].payload.left, first.seconds)
		expect.equal(Schema.validate(env.data), nil)
		-- Again: the time adds up (like a potion earned).
		Stats.setTrophies(env.data, price)
		env.handlers.BuyPotion(PLAYER, first.kind)
		expect.equal(Stats.potionSecondsOf(env.data, first.kind), first.seconds * 2)
		expect.truthy(BigNum.isZero(Stats.trophiesOf(env.data)))
	end)

	t.test("no potion without the Trophies, an unknown kind or the data", function()
		local price = rules.priceOf(first.kind, 0)
		local env = setup(BigNum.sub(price, BigNum.fromNumber(1)))
		expect.falsy(env.feature.buyPotion(PLAYER :: any, first.kind))
		expect.falsy(env.feature.buyPotion(PLAYER :: any, "nope"))
		expect.falsy(env.feature.buyPotion(PLAYER :: any, 5 :: any))
		expect.equal(#env.sections, 0)
		env.ready = false
		expect.falsy(env.feature.buyPotion(PLAYER :: any, first.kind))
	end)

	-- Screen -------------------------------------------------------------------------

	local function none(_key)
		return false
	end

	t.test("the cards: the Game Passes, the exclusive trails, then the paid eggs if allowed", function()
		local data = Schema.default(1)
		local screen = ShopView.screen(data, none, true)
		local passes, trails, eggs = 0, 0, 0
		for _, card in screen.cards do
			if card.kind == "pass" then
				passes += 1
				expect.equal(trails + eggs, 0) -- the passes come first
			elseif card.kind == "trail" then
				trails += 1
			else
				eggs += 1
			end
		end
		expect.equal(passes, #Products.shelf)
		expect.equal(trails, #Trails.default.paidTrails())
		local paid = 0
		for index = 1, Pets.default.eggCount() do
			if Pets.default.isPaidEgg(Pets.default.eggAt(index) :: string) then
				paid += 1
			end
		end
		expect.equal(eggs, paid)
		expect.equal(screen.cards[1].price, string.format(Labels.store.price, (Products.passes :: any)[Products.shelf[1]].price))
		-- Where paid random items are not allowed, no paid eggs.
		for _, card in ShopView.screen(data, none, false).cards do
			expect.truthy(card.kind ~= "egg")
		end
	end)

	t.test("owned: a pass the server says, or an exclusive trail in the data", function()
		local data = Schema.default(1)
		local trail = Trails.default.paidTrails()[1]
		local function owns(key)
			return key == "powerX2"
		end
		Stats.addTrail(data, trail)
		local owned = {}
		for _, card in ShopView.screen(data, owns, true).cards do
			if card.owned then
				table.insert(owned, card.key)
			end
		end
		expect.equal(table.concat(owned, ","), `powerX2,{Trails.default.passOf(trail)}`)
	end)

	t.test("the potions show their price from the best Stage and whether it is affordable", function()
		local data = Schema.default(1)
		Stats.setHighestStageCleared(data, 9)
		local price = rules.priceOf(first.kind, 9)
		Stats.setTrophies(data, price)
		local card = ShopView.screen(data, none, true).potions[1]
		expect.equal(card.kind, first.kind)
		expect.equal(card.price, NumberFormat.short(price))
		expect.truthy(card.affordable)
		expect.equal(card.text, string.format(Labels.shop.potion, "2", Labels.potions.boosts[first.kind], first.seconds // 60))
		Stats.setTrophies(data, BigNum.sub(price, BigNum.fromNumber(1)))
		expect.falsy(ShopView.screen(data, none, true).potions[1].affordable)
	end)

	t.test("the panel draws the cards (OWNED when owned) and reports presses", function()
		local ShopPanel = require(client.ui.ShopPanel)
		local window = ShopPanel.build()
		local data = Schema.default(1)
		local function owns(key)
			return key == Products.shelf[1]
		end
		ShopPanel.render(ShopView.screen(data, owns, true))
		local texts = ShopPanel.texts()
		local firstPass = (Products.passes :: any)[Products.shelf[1]]
		local secondPass = (Products.passes :: any)[Products.shelf[2]]
		expect.truthy(string.find(texts.cards, `{firstPass.name}={Labels.store.owned}`, 1, true) == 1)
		expect.truthy(string.find(texts.cards, `{secondPass.name}={string.format(Labels.store.price, secondPass.price)}`, 1, true) ~= nil)
		local eggName = (Labels.pets.eggs :: any)[Pets.default.eggAt(4) :: string]
		expect.truthy(string.find(texts.cards, eggName, 1, true) ~= nil)
		expect.truthy(string.find(texts.potions, `{Labels.potions.names[first.kind]}=`, 1, true) == 1)
		-- A restricted player: the eggs hide.
		ShopPanel.render(ShopView.screen(data, owns, false))
		expect.equal(string.find(ShopPanel.texts().cards, eggName, 1, true), nil)
		local presses = {}
		ShopPanel.on("potion", function(kind)
			table.insert(presses, kind)
		end)
		ShopPanel.press("potion", first.kind)
		expect.equal(presses[1], first.kind)
		window:Destroy()
	end)

	t.test("a paid egg's card opens on the screen with every chance", function()
		local EggCard = require(client.ui.EggCard)
		local PetsView = require(client.state.PetsView)
		local index = 4
		local egg = Pets.default.eggAt(index) :: string
		expect.truthy(Pets.default.isPaidEgg(egg))
		expect.throws(function()
			EggCard.newScreen(1) -- a Trophy egg
		end)
		local card = EggCard.newScreen(index)
		card.render(PetsView.egg(Schema.default(1), index, "ready") :: any, { owned = false, on = false })
		local texts = card.texts()
		expect.equal(texts.pets, tostring(#Pets.default.eggEntries(egg)))
		local first = Pets.default.eggProducts(egg)[1]
		expect.equal(texts[`open{first.count}`], string.format(Labels.pets.openPaid, first.count, string.format(Labels.store.price, (Products.products :: any)[first.key].price)))
		card.destroy()
	end)
end

-- Tests for Robux purchases (Phase 9, step 1): Developer Products given once
-- and saved before Roblox is told (Server.platform.Purchases), and Game
-- Passes in Server.platform.Entitlements.
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local shared = game:GetService("ReplicatedStorage").Shared
	local Purchases = require(server.platform.Purchases)
	local Entitlements = require(server.platform.Entitlements)
	local Schema = require(server.platform.PlayerData.Schema)
	local BigNum = require(shared.core.BigNum)
	local Products = require(shared.config.Products)
	local Balance = require(shared.config.Balance)
	local Stats = require(shared.rules.Stats)
	local expect = t.expect

	local PLAYER = { Name = "Buyer", UserId = 7 }
	local GRANTED = Enum.ProductPurchaseDecision.PurchaseGranted
	local NOT_YET = Enum.ProductPurchaseDecision.NotProcessedYet

	local function setup()
		local env = { data = Schema.default(1), saved = nil, canSave = true, ready = true, here = true, after = 0, logs = {} }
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
		env.purchases = Purchases.new({
			playerData = {
				get = function()
					return if env.ready then env.data else nil
				end,
				update = function(_player, mutator)
					if not env.ready then
						return false
					end
					local draft = copy(env.data)
					mutator(draft)
					env.data = draft
					return true
				end,
				commit = function()
					if env.canSave then
						env.saved = copy(env.data)
					end
					return env.canSave
				end,
			},
			playerOf = function(userId)
				return if env.here and userId == PLAYER.UserId then PLAYER :: any else nil
			end,
			productIds = { trophies = 111 },
			now = function()
				return 500
			end,
			log = function(message)
				table.insert(env.logs, message)
			end,
		})
		env.purchases.handle("trophies", {
			sections = { "stats" },
			give = function(_player, draft)
				Stats.addTrophies(draft, BigNum.fromNumber(10))
			end,
			after = function()
				env.after += 1
			end,
		})
		return env
	end

	local function receipt(id)
		return { PlayerId = PLAYER.UserId, ProductId = 111, PurchaseId = id }
	end

	t.test("a purchase is given once, saved, then confirmed", function()
		local env = setup()
		expect.equal(env.purchases.processReceipt(receipt("abc")), GRANTED)
		expect.truthy(BigNum.eq(Stats.trophiesOf(env.saved), BigNum.fromNumber(10)))
		expect.equal(env.saved.purchases.receipts.abc, 500)
		expect.equal(env.after, 1)
		-- Roblox sends it again: not given twice.
		expect.equal(env.purchases.processReceipt(receipt("abc")), GRANTED)
		expect.truthy(BigNum.eq(Stats.trophiesOf(env.data), BigNum.fromNumber(10)))
		expect.equal(Schema.validate(env.data), nil)
	end)

	t.test("the Robux spent count with the receipt, once; a test purchase counts none (Phase 10)", function()
		local env = setup()
		local paid = receipt("r1")
		paid.CurrencySpent = 49
		expect.equal(env.purchases.processReceipt(paid), GRANTED)
		expect.equal(Stats.robuxSpentOf(env.saved), 49)
		expect.equal(env.purchases.processReceipt(paid), GRANTED) -- sent again
		expect.equal(Stats.robuxSpentOf(env.data), 49)
		expect.equal(env.purchases.grantKey(PLAYER :: any, "trophies", "test-1"), GRANTED)
		expect.equal(Stats.robuxSpentOf(env.data), 49)
		local odd = receipt("r2")
		odd.CurrencySpent = -5
		expect.equal(env.purchases.processReceipt(odd), GRANTED)
		expect.equal(Stats.robuxSpentOf(env.data), 49)
		expect.equal(Schema.validate(env.data), nil)
	end)

	t.test("not confirmed while it cannot be saved; given once when Roblox retries", function()
		local env = setup()
		env.canSave = false
		expect.equal(env.purchases.processReceipt(receipt("x1")), NOT_YET)
		expect.equal(env.after, 0)
		env.canSave = true
		expect.equal(env.purchases.processReceipt(receipt("x1")), GRANTED)
		expect.truthy(BigNum.eq(Stats.trophiesOf(env.data), BigNum.fromNumber(10))) -- once
		expect.equal(env.after, 1)
	end)

	t.test("unknown products, absent players and data not ready wait for a retry", function()
		local env = setup()
		expect.equal(env.purchases.processReceipt({ PlayerId = 7, ProductId = 999, PurchaseId = "u" }), NOT_YET)
		env.here = false
		expect.equal(env.purchases.processReceipt(receipt("p")), NOT_YET)
		env.here = true
		env.ready = false
		expect.equal(env.purchases.processReceipt(receipt("p")), NOT_YET)
		expect.equal(env.purchases.productKey(111), "trophies")
	end)

	t.test("only the newest receipts are kept", function()
		local env = setup()
		for index = 1, Purchases.KEEP + 5 do
			env.data.purchases.receipts[`old{index}`] = index
		end
		env.purchases.processReceipt(receipt("new"))
		local count = 0
		for _ in env.data.purchases.receipts do
			count += 1
		end
		expect.equal(count, Purchases.KEEP)
		expect.truthy(env.data.purchases.receipts.new ~= nil)
		expect.equal(env.data.purchases.receipts.old1, nil)
	end)

	t.test("Game Passes: owned when Roblox says so; the test experience is free unless TestPaid", function()
		local owns = { [42] = true }
		local paid = false
		local fake = Entitlements.new(123, {
			ownsPass = function(_player, id)
				return owns[id] == true
			end,
			testPaid = function()
				return paid
			end,
		})
		local player = { Name = "Anyone" } :: any
		expect.falsy(fake.has(player, "opAuto"))
		fake.grant(player, "opAuto")
		expect.truthy(fake.has(player, "opAuto"))
		fake.forget(player)
		expect.falsy(fake.has(player, "opAuto"))
		local testing = Entitlements.new(10780131646, {
			ownsPass = function()
				return false
			end,
			testPaid = function()
				return paid
			end,
		})
		expect.truthy(testing.has(player, "opAuto"))
		paid = true
		expect.falsy(testing.has(player, "opAuto")) -- the paid game, to try buying
		expect.truthy(testing.has(player, "testTools")) -- but the test tools stay (TestBuy)
	end)

	t.test("a product key goes the same way as a receipt (TestBuy's path)", function()
		local env = setup()
		expect.equal(env.purchases.grantKey(PLAYER :: any, "trophies", "test-1"), GRANTED)
		expect.truthy(BigNum.eq(Stats.trophiesOf(env.saved), BigNum.fromNumber(10)))
		expect.equal(env.purchases.grantKey(PLAYER :: any, "trophies", "test-1"), GRANTED) -- once
		expect.truthy(BigNum.eq(Stats.trophiesOf(env.data), BigNum.fromNumber(10)))
		expect.equal(env.purchases.grantKey(PLAYER :: any, "nothing", "test-2"), NOT_YET)
	end)

	t.test("the passes a player has are listed, and a change is told", function()
		local paid = false
		local fake = Entitlements.new(10780131646, {
			ownsPass = function()
				return false
			end,
			testPaid = function()
				return paid
			end,
		})
		local player = { Name = "Anyone" } :: any
		local told = 0
		fake.onChange(function()
			told += 1
		end)
		expect.truthy(table.find(fake.owned(player), "opAuto") ~= nil) -- free in the test experience
		paid = true
		expect.equal(table.find(fake.owned(player), "opAuto"), nil)
		fake.grant(player, "opAuto")
		expect.equal(told, 1)
		expect.truthy(table.find(fake.owned(player), "opAuto") ~= nil)
	end)

	t.test("the client's Store shows prices from the table and what the server says is owned", function()
		local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
		local Store = require(client.platform.Store)
		local Labels = require(shared.content.Labels)
		expect.equal(Store.priceText("opAuto"), string.format(Labels.store.price, Products.passes.opAuto.price))
		expect.equal(Store.priceText("revive"), string.format(Labels.store.price, Products.products.revive.price))
		local changes = 0
		Store.onChange(function()
			changes += 1
		end)
		Store.setOwned({ "autoHatch" })
		expect.truthy(Store.owns("autoHatch"))
		expect.falsy(Store.owns("opAuto"))
		expect.equal(changes, 1)
		local notices = {}
		Store.setNotice(function(text)
			table.insert(notices, text)
		end)
		Store.buy("opAuto") -- no ids in the Dev Test: a notice
		expect.equal(notices[1], Labels.store.notYet)
		Store.setOwned({})
	end)

	t.test("passes with an effect: x2 Power, x2 Trophies, pet slots (Phase 9)", function()
		local data = Schema.default(1)
		local click = Stats.clickGain(data)
		local bonus = Stats.trophyBonusOf(data)
		local slots = Stats.petSlotsOf(data)
		expect.truthy(Stats.setPasses(data, { "powerX2", "trophiesX2", "petSlot6", "petSlot7", "opAuto" }))
		expect.falsy(Stats.ownsPass(data, "opAuto")) -- no effect on the numbers: not copied
		expect.equal(Schema.validate(data), nil)
		local effects = Balance.passes.effects
		expect.truthy(BigNum.eq(Stats.clickGain(data), BigNum.mul(click, BigNum.fromNumber(effects.powerX2.power))))
		expect.equal(Stats.trophyBonusOf(data), bonus * effects.trophiesX2.trophies)
		expect.equal(Stats.petSlotsOf(data), slots + effects.petSlot6.petSlots + effects.petSlot7.petSlots)
		expect.falsy(Stats.setPasses(data, { "powerX2", "trophiesX2", "petSlot6", "petSlot7" })) -- the same
		expect.truthy(Stats.setPasses(data, {}))
		expect.equal(data.purchases.passes, nil)
		expect.truthy(BigNum.eq(Stats.clickGain(data), click))
		data.purchases.passes = { powerX2 = false }
		expect.equal(Schema.validate(data), "purchases is invalid")
	end)

	t.test("purchase credits: added, used one at a time, saved", function()
		local data = Schema.default(1)
		expect.equal(Stats.creditsOf(data, "revive"), 0)
		expect.falsy(Stats.useCredit(data, "revive"))
		Stats.addCredit(data, "revive")
		Stats.addCredit(data, "revive")
		expect.equal(Stats.creditsOf(data, "revive"), 2)
		expect.equal(Schema.validate(data), nil)
		expect.truthy(Stats.useCredit(data, "revive"))
		expect.truthy(Stats.useCredit(data, "revive"))
		expect.falsy(Stats.useCredit(data, "revive"))
		expect.equal(data.purchases.credits.revive, nil)
		data.purchases.credits = { revive = -1 }
		expect.equal(Schema.validate(data), "purchases is invalid")
	end)

	t.test("every product and pass has a price and a name", function()
		for _, group in { Products.passes, Products.products } do
			for key, row in group do
				expect.truthy(type(row.price) == "number" and row.price > 0)
				expect.truthy(type(row.name) == "string" and row.name ~= "")
			end
		end
	end)

	t.test("version 16 data migrates to version 17: no purchases yet", function()
		local v16 = Schema.default(1)
		v16.purchases = nil
		v16.stats.bestPower = nil -- version 18 (Phase 10)
		local data = Schema.migrations[17](Schema.migrations[16](v16))
		expect.equal(Schema.validate(data), nil)
		expect.equal(next(data.purchases.receipts), nil)
		local wrong = Schema.default(1)
		wrong.purchases.receipts.x = -1
		expect.equal(Schema.validate(wrong), "purchases is invalid")
	end)
end

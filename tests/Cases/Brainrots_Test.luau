-- Tests for the Brainrots (Shared.rules.Brainrots) and the click's base in
-- the player data (Shared.rules.Stats). Numbers come from Balance.
return function(t)
	local Schema = require(game:GetService("ServerScriptService").Server.platform.PlayerData.Schema)
	local shared = game:GetService("ReplicatedStorage").Shared
	local BigNum = require(shared.core.BigNum)
	local Balance = require(shared.config.Balance)
	local Brainrots = require(shared.rules.Brainrots)
	local Stages = require(shared.rules.Stages)
	local Stats = require(shared.rules.Stats)
	local expect = t.expect

	local rules = Brainrots.default
	local N = BigNum.fromNumber

	t.test("the list follows Balance, in podium order, and is valid", function()
		expect.equal(Brainrots.validate(Balance.brainrots), nil)
		expect.equal(rules.count(), #Balance.brainrots)
		for index, row in Balance.brainrots do
			expect.equal(rules.idAt(index), row.id)
			expect.equal(rules.indexOf(row.id), index)
			expect.equal(rules.baseOf(row.id), row.base)
			expect.truthy(BigNum.eq(rules.priceOf(row.id), Stages.default.rewardOf(row.price, 1)))
		end
		expect.equal(rules.idAt(rules.count() + 1), nil)
	end)

	t.test("the first Brainrot beats no Brainrot; each beats and costs more than the one before", function()
		local ids = rules.ids()
		expect.truthy(rules.baseOf(ids[1]) > Balance.click.power)
		for index = 2, #ids do
			expect.truthy(rules.baseOf(ids[index]) > rules.baseOf(ids[index - 1]))
			expect.truthy(BigNum.gt(rules.priceOf(ids[index]), rules.priceOf(ids[index - 1])))
		end
	end)

	t.test("an unknown Brainrot is a bug", function()
		expect.falsy(rules.has("jetpack"))
		expect.throws(function()
			rules.baseOf("jetpack")
		end)
		expect.throws(function()
			rules.priceOf("jetpack")
		end)
	end)

	t.test("refuses rows with a typo", function()
		local function row(change)
			local r = { id = "x", base = 2, price = 3 }
			change(r)
			return { r }
		end
		for _, change in {
			function(r) r.id = "" end,
			function(r) r.id = "has space" end,
			function(r) r.base = 0 end,
			function(r) r.base = math.huge end,
			function(r) r.price = 0 end,
			function(r) r.price = 2.5 end,
		} do
			expect.truthy(Brainrots.validate(row(change)) ~= nil)
		end
		local twice = row(function() end)
		table.insert(twice, twice[1])
		expect.truthy(Brainrots.validate(twice) ~= nil)
	end)

	-- Player data ------------------------------------------------------------------

	t.test("no Brainrot: the click's base is click.power", function()
		local data = Schema.default(1)
		expect.equal(Stats.equippedBrainrotOf(data), nil)
		expect.truthy(BigNum.eq(Stats.clickBaseOf(data), N(Balance.click.power)))
		expect.truthy(BigNum.eq(Stats.clickGain(data), N(Balance.click.power)))
	end)

	t.test("the equipped Brainrot is the base; the multipliers go on top", function()
		local data = Schema.default(1)
		local id = rules.idAt(3) :: string
		local withoutPower = Stats.clickGain(data)
		Stats.addBrainrot(data, id)
		expect.truthy(Stats.ownsBrainrot(data, id))
		expect.truthy(BigNum.eq(Stats.clickGain(data), withoutPower)) -- owned is not equipped
		Stats.equipBrainrot(data, id)
		expect.equal(Stats.equippedBrainrotOf(data), id)
		expect.truthy(BigNum.eq(Stats.clickGain(data), N(rules.baseOf(id))))
		Stats.setRebirths(data, 2)
		expect.truthy(BigNum.eq(Stats.clickGain(data), BigNum.mul(N(rules.baseOf(id)), Stats.clickMultiplier(data))))
		expect.equal(Schema.validate(data), nil)
		Stats.equipBrainrot(data, nil)
		expect.truthy(BigNum.eq(Stats.clickBaseOf(data), N(Balance.click.power)))
	end)

	t.test("equipping one not owned is a bug", function()
		local data = Schema.default(1)
		expect.throws(function()
			Stats.equipBrainrot(data, rules.idAt(1) :: string)
		end)
	end)

	t.test("one no longer in Balance falls back to click.power", function()
		local data = Schema.default(1)
		data.stats.brainrots = { owned = { gone = true }, equipped = "gone" }
		expect.truthy(BigNum.eq(Stats.clickBaseOf(data), N(Balance.click.power)))
	end)

	t.test("Brainrots survive a Rebirth: they are saved apart from the Power", function()
		local data = Schema.default(1)
		local id = rules.idAt(1) :: string
		Stats.addBrainrot(data, id)
		Stats.equipBrainrot(data, id)
		Stats.setPower(data, BigNum.ZERO)
		Stats.setRebirths(data, Stats.rebirthsOf(data) + 1)
		expect.equal(Stats.equippedBrainrotOf(data), id)
	end)
end

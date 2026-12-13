-- Contract tests for ReplicatedStorage.Shared.rules.Stats.
return function(t)
	local Schema = require(game:GetService("ServerScriptService").Server.platform.PlayerData.Schema)
	local shared = game:GetService("ReplicatedStorage").Shared
	local BigNum = require(shared.core.BigNum)
	local Balance = require(shared.config.Balance)
	local Stats = require(shared.rules.Stats)
	local expect = t.expect

	t.test("the Power stays whole: the fraction of a gain carries to the next", function()
		local data = Schema.default(1)
		-- A worn trail makes a click worth a fraction more than 1.
		local trail = Balance.trails.list[1]
		Stats.addTrail(data, trail.id)
		Stats.equipTrail(data, trail.id)
		local each = BigNum.toNumber(Stats.clickGain(data))
		expect.truthy(each % 1 ~= 0)
		local exact = 0
		for _ = 1, 50 do
			Stats.addClicks(data, 1)
			exact += each
			local power = BigNum.toNumber(Stats.powerOf(data))
			expect.equal(power % 1, 0)
			expect.truthy(math.abs(power + Stats.powerCarryOf(data) - exact) < 1e-6)
			expect.equal(Schema.validate(data), nil)
		end
		-- Many clicks at once give the same as one by one.
		local other = Schema.default(1)
		Stats.addTrail(other, trail.id)
		Stats.equipTrail(other, trail.id)
		Stats.addClicks(other, 50)
		expect.truthy(BigNum.eq(Stats.powerOf(other), Stats.powerOf(data)))
		-- What the client predicts matches.
		local whole, carry = Stats.clicksGain(Schema.default(1), 3, nil, 0.5)
		expect.truthy(BigNum.eq(whole, BigNum.fromNumber(3)))
		expect.near(carry, 0.5, 1e-9)
		-- Huge gains have no fractions to keep.
		local big = Schema.default(1)
		Stats.setRebirths(big, 0)
		local gain = Stats.clicksGain(big, 1e20)
		expect.truthy(BigNum.eq(gain, BigNum.mul(Stats.clickGain(big), BigNum.fromNumber(1e20))))
	end)

	t.test("reads the Power of a new profile as zero", function()
		expect.truthy(BigNum.isZero(Stats.powerOf(Schema.default(1))))
	end)

	t.test("stores a Power that reads back the same and stays valid", function()
		local data = Schema.default(1)
		for _, value in { BigNum.fromNumber(1), BigNum.fromNumber(123456789), BigNum.new(4.2, 300), BigNum.new(1, 1e9) } do
			Stats.setPower(data, value)
			expect.truthy(BigNum.eq(Stats.powerOf(data), value))
			expect.equal(Schema.validate(data), nil)
		end
	end)

	t.test("with no Rebirths a click is worth the Power set in Balance", function()
		local data = Schema.default(1)
		expect.truthy(BigNum.eq(Stats.clickGain(data), BigNum.fromNumber(Balance.click.power)))
		expect.equal(Balance.click.power, 1)
	end)

	t.test("the click is multiplied by the Rebirth multiplier", function()
		local Rebirth = require(shared.rules.Rebirth)
		local data = Schema.default(1)
		for _, count in { 1, 2, 9, 499 } do
			Stats.setRebirths(data, count)
			expect.equal(Stats.rebirthsOf(data), count)
			local expected = BigNum.mul(BigNum.fromNumber(Balance.click.power), Rebirth.default.multiplierOf(count))
			expect.truthy(BigNum.eq(Stats.clickGain(data), expected))
			expect.truthy(BigNum.eq(Stats.clickMultiplier(data), Rebirth.default.multiplierOf(count)))
		end
		-- With k = 1: x2 after the first Rebirth, x500 after the 499th.
		Stats.setRebirths(data, 499)
		expect.truthy(BigNum.eq(Stats.clickGain(data), BigNum.fromNumber(500)))
	end)

	t.test("computing the click gain does not change the data", function()
		local data = Schema.default(1)
		Stats.setPower(data, BigNum.fromNumber(42))
		Stats.clickGain(data)
		expect.equal(data.stats.power, "4.2e1")
	end)

	t.test("refuses to read Power from broken data instead of guessing", function()
		local data = Schema.default(1)
		data.stats.power = "garbage"
		expect.throws(function()
			Stats.powerOf(data)
		end)
	end)
end

-- Contract tests for ReplicatedStorage.Shared.rules.Stats.
return function(t)
	local Schema = require(game:GetService("ServerScriptService").Server.platform.PlayerData.Schema)
	local shared = game:GetService("ReplicatedStorage").Shared
	local BigNum = require(shared.core.BigNum)
	local Balance = require(shared.config.Balance)
	local Stats = require(shared.rules.Stats)
	local expect = t.expect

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

	t.test("a click is worth the Power set in Balance (no multipliers yet)", function()
		local data = Schema.default(1)
		expect.truthy(BigNum.eq(Stats.clickGain(data), BigNum.fromNumber(Balance.click.power)))
		expect.equal(Balance.click.power, 1)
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

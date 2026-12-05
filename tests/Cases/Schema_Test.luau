-- Contract tests for ServerScriptService.Server.platform.PlayerData.Schema.
return function(t)
	local Schema = require(game:GetService("ServerScriptService").Server.platform.PlayerData.Schema)
	local shared = game:GetService("ReplicatedStorage").Shared
	local BigNum = require(shared.core.BigNum)
	local Progression = require(shared.rules.Progression)
	local expect = t.expect

	local function v1Data()
		return { meta = { createdAt = 5, sessionCount = 10 } }
	end

	-- Runs every migration from `version` up to the current one.
	local function migrateFrom(version, data)
		for from = version, Schema.VERSION - 1 do
			data = Schema.migrations[from](data)
		end
		return data
	end

	t.test("every older version has a migration to the next", function()
		expect.equal(Schema.VERSION, 2)
		for from = 1, Schema.VERSION - 1 do
			expect.equal(type(Schema.migrations[from]), "function")
		end
	end)

	t.test("a new profile is valid and starts with zero Power at the start Level", function()
		local data = Schema.default(1000)
		expect.equal(Schema.validate(data), nil)
		expect.equal(data.meta.createdAt, 1000)
		expect.equal(data.meta.sessionCount, 0)
		expect.equal(data.stats.power, "0e0")
		local power = BigNum.deserialize(data.stats.power)
		expect.truthy(power ~= nil and BigNum.isZero(power))
		expect.equal(Progression.default.levelOf(power), Progression.default.startLevel)
	end)

	t.test("version 1 data migrates to valid current data, keeping what it had", function()
		local data = migrateFrom(1, v1Data())
		expect.equal(Schema.validate(data), nil)
		expect.equal(data.stats.power, "0e0")
		expect.equal(data.meta.createdAt, 5)
		expect.equal(data.meta.sessionCount, 10)
	end)

	t.test("migration 1 refuses data that already has stats", function()
		local data = v1Data()
		data.stats = { power = "5e0" }
		expect.throws(function()
			Schema.migrations[1](data)
		end)
	end)

	t.test("accepts any canonical, non-negative Power", function()
		for _, text in { "0e0", "1e0", "1.5e3", "9.99999999999999e300", "1e9007199254740991" } do
			local data = Schema.default(1)
			data.stats.power = text
			if Schema.validate(data) ~= nil then
				error(`{text} was refused: {Schema.validate(data)}`)
			end
		end
		local data = Schema.default(1)
		data.stats.power = BigNum.serialize(BigNum.new(4.2, 123456))
		expect.equal(Schema.validate(data), nil)
	end)

	t.test("refuses missing or malformed Power", function()
		local function withStats(stats)
			local data = Schema.default(1)
			data.stats = stats
			return data
		end
		local function withPower(power)
			return withStats({ power = power })
		end
		local invalid = {
			withStats(nil),
			withStats("not a table"),
			withPower(nil),
			withPower(100), -- a plain number, not the text form
			withPower("abc"),
			withPower("-1e0"),
			withPower("10e0"), -- not canonical: the mantissa must be below 10
			withPower("1e"),
			withPower(""),
			withPower(string.rep("1", 50)),
		}
		for index, data in invalid do
			if Schema.validate(data) == nil then
				error(`invalid data {index} was accepted`)
			end
		end
	end)
end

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
		expect.equal(Schema.VERSION, 18)
		for from = 1, Schema.VERSION - 1 do
			expect.equal(type(Schema.migrations[from]), "function")
		end
	end)

	t.test("17 -> 18: the best Power starts at the Power, no Robux spent (Phase 10)", function()
		local data = migrateFrom(1, v1Data())
		expect.equal(Schema.validate(data), nil)
		expect.equal(data.stats.bestPower, data.stats.power)
		expect.equal(data.purchases.robuxSpent, 0)
		-- A version 17 profile with Power keeps it as its best.
		local old = Schema.default(1)
		old.stats.bestPower = nil
		old.purchases.robuxSpent = nil
		old.stats.power = "4.5e12"
		local migrated = Schema.migrations[17](old)
		expect.equal(migrated.stats.bestPower, "4.5e12")
		expect.equal(Schema.validate(migrated), nil)
		migrated.purchases.robuxSpent = -1
		expect.truthy(Schema.validate(migrated) ~= nil)
		migrated.purchases.robuxSpent = 3
		migrated.stats.bestPower = "nope"
		expect.truthy(Schema.validate(migrated) ~= nil)
	end)

	t.test("a new profile is valid and starts with zero Power at the start Level", function()
		local data = Schema.default(1000)
		expect.equal(Schema.validate(data), nil)
		expect.equal(data.meta.createdAt, 1000)
		expect.equal(data.meta.sessionCount, 0)
		expect.equal(data.stats.power, "0e0")
		expect.equal(data.stats.rebirths, 0)
		expect.equal(data.stats.trophies, "0e0")
		expect.equal(data.stats.highestStageCleared, 0)
		local power = BigNum.deserialize(data.stats.power)
		expect.truthy(power ~= nil and BigNum.isZero(power))
		expect.equal(Progression.default.levelOf(power), Progression.default.startLevel)
	end)

	t.test("version 1 data migrates to valid current data, keeping what it had", function()
		local data = migrateFrom(1, v1Data())
		expect.equal(Schema.validate(data), nil)
		expect.equal(data.stats.power, "0e0")
		expect.equal(data.stats.rebirths, 0)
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

	t.test("version 2 data migrates to version 3 keeping its Power, with no Rebirths", function()
		local v2 = { meta = { createdAt = 5, sessionCount = 10 }, stats = { power = "3.13e2" } }
		local data = migrateFrom(2, v2)
		expect.equal(Schema.validate(data), nil)
		expect.equal(data.stats.power, "3.13e2")
		expect.equal(data.stats.rebirths, 0)
		expect.equal(data.meta.sessionCount, 10)
	end)

	t.test("migration 2 refuses data that already has rebirths or has no stats", function()
		expect.throws(function()
			Schema.migrations[2]({ meta = { createdAt = 5, sessionCount = 1 }, stats = { power = "0e0", rebirths = 3 } })
		end)
		expect.throws(function()
			Schema.migrations[2]({ meta = { createdAt = 5, sessionCount = 1 } })
		end)
	end)

	t.test("version 3 data migrates to version 4 keeping everything, with no Trophies", function()
		local v3 = { meta = { createdAt = 5, sessionCount = 10 }, stats = { power = "3.13e2", rebirths = 4 } }
		local data = migrateFrom(3, v3)
		expect.equal(Schema.validate(data), nil)
		expect.equal(data.stats.power, "3.13e2")
		expect.equal(data.stats.rebirths, 4)
		expect.equal(data.stats.trophies, "0e0")
		expect.equal(data.stats.highestStageCleared, 0)
		expect.equal(data.meta.sessionCount, 10)
	end)

	t.test("migration 3 refuses data that already has Trophies or Stage progress, or no stats", function()
		expect.throws(function()
			Schema.migrations[3]({ meta = { createdAt = 5, sessionCount = 1 }, stats = { power = "0e0", rebirths = 0, trophies = "1e0" } })
		end)
		expect.throws(function()
			Schema.migrations[3]({
				meta = { createdAt = 5, sessionCount = 1 },
				stats = { power = "0e0", rebirths = 0, highestStageCleared = 2 },
			})
		end)
		expect.throws(function()
			Schema.migrations[3]({ meta = { createdAt = 5, sessionCount = 1 } })
		end)
	end)

	t.test("version 4 data migrates to version 5 keeping everything, with no Upgrades", function()
		local v4 = {
			meta = { createdAt = 5, sessionCount = 10 },
			stats = { power = "3.13e2", rebirths = 4, trophies = "2.6e1", highestStageCleared = 3 },
		}
		local data = migrateFrom(4, v4)
		expect.equal(Schema.validate(data), nil)
		expect.equal(data.stats.trophies, "2.6e1")
		expect.equal(data.stats.highestStageCleared, 3)
		expect.equal(next(data.stats.upgrades), nil)
	end)

	t.test("migration 4 refuses data that already has Upgrades or no stats", function()
		expect.throws(function()
			Schema.migrations[4]({ meta = { createdAt = 5, sessionCount = 1 }, stats = { upgrades = {} } })
		end)
		expect.throws(function()
			Schema.migrations[4]({ meta = { createdAt = 5, sessionCount = 1 } })
		end)
	end)

	t.test("version 5 data migrates to version 6 keeping everything, with no Brainrots", function()
		local v5 = {
			meta = { createdAt = 5, sessionCount = 10 },
			stats = { power = "3.13e2", rebirths = 4, trophies = "2.6e1", highestStageCleared = 3, upgrades = { damage = 2 } },
		}
		local data = migrateFrom(5, v5)
		expect.equal(Schema.validate(data), nil)
		expect.equal(data.stats.upgrades.damage, 2)
		expect.equal(next(data.stats.brainrots.owned), nil)
		expect.equal(data.stats.brainrots.equipped, nil)
		expect.throws(function()
			Schema.migrations[5]({ meta = { createdAt = 5, sessionCount = 1 }, stats = { brainrots = {} } })
		end)
	end)

	t.test("version 6 data migrates to version 7 with no pets and announcements on", function()
		local v6 = Schema.default(1)
		v6.pets = nil
		v6.settings = nil
		local data = Schema.migrations[7](Schema.migrations[6](v6))
		-- The settings made here also go through their later migration.
		expect.equal(Schema.validate(Schema.migrations[15](table.clone(data))), nil)
		expect.equal(next(data.pets.owned), nil)
		expect.equal(#data.pets.equipped, 0)
		expect.equal(data.pets.next, 1)
		expect.equal(data.settings.announcements, true)
		expect.throws(function()
			Schema.migrations[6](Schema.default(1))
		end)
	end)

	t.test("version 7 data migrates to version 8: the pets owned are seen", function()
		local v7 = Schema.default(1)
		v7.pets.seen = nil
		v7.pets.owned["1"] = { s = "pet03", t = 1 }
		local data = Schema.migrations[7](v7)
		expect.equal(Schema.validate(data), nil)
		expect.equal(data.pets.seen.pet03, true)
		expect.throws(function()
			Schema.migrations[7](Schema.default(1))
		end)
	end)

	t.test("version 8 data migrates to version 9: no titles yet", function()
		local v8 = Schema.default(1)
		v8.titles = nil
		local data = Schema.migrations[8](v8)
		expect.equal(Schema.validate(data), nil)
		expect.equal(next(data.titles.owned), nil)
		expect.equal(data.titles.equipped, nil)
		expect.throws(function()
			Schema.migrations[8](Schema.default(1))
		end)
	end)

	t.test("version 9 data migrates to version 10: no trails yet", function()
		local v9 = Schema.default(1)
		v9.trails = nil
		local data = Schema.migrations[9](v9)
		expect.equal(Schema.validate(data), nil)
		expect.equal(next(data.trails.owned), nil)
		expect.throws(function()
			Schema.migrations[9](Schema.default(1))
		end)
	end)

	t.test("version 10 data migrates to version 11: the Power becomes whole, its fraction kept", function()
		local v10 = Schema.default(1)
		v10.stats.powerCarry = nil
		v10.stats.power = BigNum.serialize(BigNum.fromNumber(105.6))
		local data = Schema.migrations[10](v10)
		expect.equal(Schema.validate(data), nil)
		expect.truthy(BigNum.eq(BigNum.deserialize(data.stats.power) :: any, BigNum.fromNumber(105)))
		expect.near(data.stats.powerCarry, 0.6, 1e-9)
		-- A huge Power has no fraction.
		local huge = Schema.default(1)
		huge.stats.powerCarry = nil
		huge.stats.power = BigNum.serialize(BigNum.new(4.2, 300))
		expect.equal(Schema.migrations[10](huge).stats.powerCarry, 0)
		expect.throws(function()
			Schema.migrations[10](Schema.default(1))
		end)
		for _, bad in { -0.1, 1, 0 / 0, "0" } do
			local wrong = Schema.default(1)
			wrong.stats.powerCarry = bad
			expect.equal(Schema.validate(wrong), "stats.powerCarry is invalid")
		end
	end)

	t.test("refuses malformed trails", function()
		local function with(change)
			local data = Schema.default(1)
			change(data)
			return Schema.validate(data)
		end
		expect.equal(with(function(d) d.trails = nil end), "trails is missing")
		expect.equal(with(function(d) d.trails.owned = nil end), "trails is malformed")
		expect.equal(with(function(d) d.trails.owned.trail01 = 1 end), "trails.owned is invalid")
		expect.equal(with(function(d) d.trails.equipped = "trail01" end), "trails.equipped is not owned")
		expect.equal(with(function(d)
			d.trails.owned.trail01 = true
			d.trails.equipped = "trail01"
		end), nil)
	end)

	t.test("refuses malformed titles", function()
		local function with(change)
			local data = Schema.default(1)
			change(data)
			return Schema.validate(data)
		end
		expect.equal(with(function(d) d.titles = nil end), "titles is missing")
		expect.equal(with(function(d) d.titles.owned = nil end), "titles is malformed")
		expect.equal(with(function(d) d.titles.owned.title01 = 1 end), "titles.owned is invalid")
		expect.equal(with(function(d) d.titles.owned[1] = true end), "titles.owned is invalid")
		expect.equal(with(function(d) d.titles.equipped = "title01" end), "titles.equipped is not owned")
		expect.equal(with(function(d)
			d.titles.owned.title01 = true
			d.titles.equipped = "title01"
		end), nil)
		-- One no longer in Balance is kept.
		expect.equal(with(function(d)
			d.titles.owned.gone = true
			d.titles.equipped = "gone"
		end), nil)
	end)

	t.test("refuses malformed pets and settings", function()
		local function with(change)
			local data = Schema.default(1)
			change(data)
			return Schema.validate(data)
		end
		expect.equal(with(function(d) d.pets = nil end), "pets is missing")
		expect.equal(with(function(d) d.pets.next = 0 end), "pets is malformed")
		expect.equal(with(function(d) d.pets.owned["1"] = { s = 3, t = 0 } end), "pets.owned is invalid")
		expect.equal(with(function(d) d.pets.equipped = { "9" } end), "pets.equipped is invalid")
		expect.equal(with(function(d)
			d.pets.owned["1"] = { s = "pet01", t = 0 }
			d.pets.equipped = { "1", "1" }
		end), "pets.equipped is invalid")
		expect.equal(with(function(d) d.settings.announcements = "yes" end), "settings.announcements is invalid")
		expect.equal(with(function(d)
			d.pets.owned["1"] = { s = "pet01", t = 2 }
			d.pets.equipped = { "1" }
		end), nil)
	end)

	t.test("refuses malformed Brainrots", function()
		local function with(brainrots)
			local data = Schema.default(1)
			data.stats.brainrots = brainrots
			return Schema.validate(data)
		end
		expect.equal(with(nil), "stats.brainrots is missing")
		expect.equal(with({}), "stats.brainrots is missing")
		expect.equal(with({ owned = { brainrot01 = false } }), "stats.brainrots.owned is invalid")
		expect.equal(with({ owned = { [1] = true } }), "stats.brainrots.owned is invalid")
		expect.equal(with({ owned = {}, equipped = "brainrot01" }), "stats.brainrots.equipped is not owned")
		expect.equal(with({ owned = { brainrot01 = true }, equipped = 3 }), "stats.brainrots.equipped is not owned")
		expect.equal(with({ owned = { brainrot01 = true }, equipped = "brainrot01" }), nil)
		-- One no longer in Balance is kept.
		expect.equal(with({ owned = { gone = true }, equipped = "gone" }), nil)
	end)

	t.test("`only` checks just those sections, but always the top level", function()
		local data = Schema.default(1)
		data.stats.power = "not a number"
		expect.equal(Schema.validate(data, { "meta" }), nil)
		expect.equal(Schema.validate(data, { "stats" }), "stats.power is invalid")
		expect.equal(Schema.validate(data), "stats.power is invalid")
		local noMeta = Schema.default(1)
		noMeta.meta = nil
		expect.equal(Schema.validate(noMeta, { "stats" }), "meta is missing")
		local numberKey = Schema.default(1)
		numberKey[1] = {}
		expect.truthy(Schema.validate(numberKey, { "stats" }) ~= nil)
		-- A later section is checked for being storable.
		local pets = Schema.default(1)
		pets.pets = { list = { 1, nil, 3 } }
		expect.truthy(Schema.validate(pets, { "pets" }) ~= nil)
		expect.truthy(Schema.validate(pets) ~= nil)
	end)

	t.test("refuses malformed Upgrades", function()
		for _, upgrades in { "none", { damage = -1 }, { damage = 1.5 }, { [1] = 2 } } do
			local data = Schema.default(1)
			data.stats.upgrades = upgrades
			if Schema.validate(data) == nil then
				error("malformed upgrades were accepted")
			end
		end
		local missing = Schema.default(1)
		missing.stats.upgrades = nil
		expect.equal(Schema.validate(missing), "stats.upgrades is missing")
		-- An id Balance no longer has is kept (harmless).
		local old = Schema.default(1)
		old.stats.upgrades = { removedOne = 3 }
		expect.equal(Schema.validate(old), nil)
	end)

	t.test("refuses malformed Trophies or Stage progress", function()
		for _, trophies in { 10, "abc", "-1e0", "10e0", false } do
			local data = Schema.default(1)
			data.stats.trophies = trophies
			if Schema.validate(data) == nil then
				error(`trophies {tostring(trophies)} was accepted`)
			end
		end
		for _, stage in { -1, 1.5, 0 / 0, math.huge, "3", false } do
			local data = Schema.default(1)
			data.stats.highestStageCleared = stage
			if Schema.validate(data) == nil then
				error(`highestStageCleared {tostring(stage)} was accepted`)
			end
		end
		local noTrophies = Schema.default(1)
		noTrophies.stats.trophies = nil
		expect.equal(Schema.validate(noTrophies), "stats.trophies is invalid")
		local noStage = Schema.default(1)
		noStage.stats.highestStageCleared = nil
		expect.equal(Schema.validate(noStage), "stats.highestStageCleared is invalid")
	end)

	t.test("accepts whole, non-negative Rebirth counts and refuses the rest", function()
		for _, count in { 0, 1, 500, 2 ^ 40 } do
			local data = Schema.default(1)
			data.stats.rebirths = count
			expect.equal(Schema.validate(data), nil)
		end
		for _, count in { -1, 1.5, 0 / 0, math.huge, "1", false } do
			local data = Schema.default(1)
			data.stats.rebirths = count
			if Schema.validate(data) == nil then
				error(`rebirths {tostring(count)} was accepted`)
			end
		end
		local missing = Schema.default(1)
		missing.stats.rebirths = nil
		expect.equal(Schema.validate(missing), "stats.rebirths is invalid")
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

-- Tests for random draws with rarities and Luck (Shared.rules.Draw).
return function(t)
	local shared = game:GetService("ReplicatedStorage").Shared
	local Draw = require(shared.rules.Draw)
	local Balance = require(shared.config.Balance)
	local expect = t.expect

	local function egg()
		return {
			{ id = "c", rarity = "common", chance = 50 },
			{ id = "r", rarity = "rare", chance = 30 },
			{ id = "e", rarity = "epic", chance = 14 },
			{ id = "l", rarity = "legendary", chance = 5 },
			{ id = "m", rarity = "mythic", chance = 0.99 },
			{ id = "s", rarity = "secret", chance = 0.01 },
		}
	end

	local function byId(chances)
		local result, total = {}, 0
		for _, entry in chances do
			result[entry.id] = entry.chance
			total += entry.chance
		end
		return result, total
	end

	t.test("the rarities follow Balance: Common first, Secret last and never lucky", function()
		local ids = Draw.rarities()
		expect.equal(#ids, #Balance.rarities)
		expect.equal(ids[1], "common")
		expect.equal(ids[#ids], "secret")
		expect.equal(Draw.sellFactor("common"), 0.1)
		expect.equal(Draw.sellFactor("secret"), 1)
		for _, row in Balance.rarities do
			expect.truthy(row.sellFactor >= 0 and row.sellFactor <= 1)
		end
	end)

	t.test("no Luck: the base chances", function()
		local chances, total = byId(Draw.chances(egg(), 1))
		expect.near(total, 100, 1e-9)
		expect.near(chances.c, 50, 1e-9)
		expect.near(chances.m, 0.99, 1e-9)
	end)

	t.test("Luck multiplies above Common, never Secret; Common takes the rest", function()
		local chances, total = byId(Draw.chances(egg(), 2))
		expect.near(total, 100, 1e-9)
		expect.near(chances.r, 60, 1e-9)
		expect.near(chances.e, 28, 1e-9)
		expect.near(chances.l, 10, 1e-9)
		expect.near(chances.m, 1.98, 1e-9)
		expect.near(chances.s, 0.01, 1e-9)
		expect.near(chances.c, 0.01, 1e-9) -- 100 - 99.99
	end)

	t.test("past 100%, the rarest come first and the lower ones are cut", function()
		local chances, total = byId(Draw.chances(egg(), 10))
		expect.near(total, 100, 1e-9)
		expect.near(chances.s, 0.01, 1e-9)
		expect.near(chances.m, 9.9, 1e-9)
		expect.near(chances.l, 50, 1e-9)
		expect.near(chances.e, 100 - 0.01 - 9.9 - 50, 1e-9) -- cut: asked 140
		expect.near(chances.r, 0, 1e-9)
		expect.near(chances.c, 0, 1e-9)
	end)

	t.test("entries of one rarity keep their proportions", function()
		local titles = {
			{ id = "a", rarity = "common", chance = 60 },
			{ id = "b", rarity = "rare", chance = 10 },
			{ id = "c", rarity = "rare", chance = 30 },
		}
		local chances = byId(Draw.chances(titles, 2))
		expect.near(chances.b, 20, 1e-9)
		expect.near(chances.c, 60, 1e-9)
		expect.near(chances.a, 20, 1e-9)
	end)

	t.test("a pick lands where the roll falls; impossible entries are never picked", function()
		local chances = Draw.chances(egg(), 1)
		expect.equal(Draw.pick(chances, 0), "c")
		expect.equal(Draw.pick(chances, 0.4999), "c")
		expect.equal(Draw.pick(chances, 0.5), "r")
		expect.equal(Draw.pick(chances, 0.9999), "s")
		local cut = Draw.chances(egg(), 10) -- Rare and Common at 0%
		expect.equal(Draw.pick(cut, 0), "e")
		expect.throws(function()
			Draw.pick(chances, 1)
		end)
	end)

	t.test("screens never see Secret", function()
		local shown = Draw.visible(Draw.chances(egg(), 1))
		expect.equal(#shown, 5)
		for _, entry in shown do
			expect.truthy(entry.rarity ~= "secret")
		end
	end)

	t.test("refuses draws with a typo", function()
		local function broken(change)
			local entries = egg()
			change(entries)
			return entries
		end
		for _, change in {
			function(e) e[1].chance = 49 end, -- adds to 99
			function(e) e[2].rarity = "ultra" end,
			function(e) e[2].id = "c" end,
			function(e) e[1].chance = 0; e[2].chance = 80 end,
			function(e) e[1].rarity = "rare" end, -- no Common
		} do
			expect.truthy(Draw.validate(broken(change)) ~= nil)
		end
		expect.truthy(Draw.validate({}) ~= nil)
		expect.throws(function()
			Draw.chances(egg(), 0.5)
		end)
	end)
end

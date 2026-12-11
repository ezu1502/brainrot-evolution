-- Tests for what the Upgrades panel shows (client state/UpgradesView) and
-- the panel itself (ui/UpgradesPanel, built off screen). Numbers come from
-- Balance through the rules, so they may change freely.
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local shared = game:GetService("ReplicatedStorage").Shared
	local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
	local Schema = require(server.platform.PlayerData.Schema)
	local BigNum = require(shared.core.BigNum)
	local NumberFormat = require(shared.core.NumberFormat)
	local Stats = require(shared.rules.Stats)
	local Upgrades = require(shared.rules.Upgrades)
	local UpgradesView = require(client.state.UpgradesView)
	local expect = t.expect

	local rules = Upgrades.default
	local N = BigNum.fromNumber

	local function rowOf(view, id)
		for _, row in view.rows do
			if row.id == id then
				return row
			end
		end
		error(`no row {id}`)
	end

	-- View ----------------------------------------------------------------------

	t.test("values read like the board: 1.3x, 0.55s, 28, x1.04M", function()
		expect.equal(UpgradesView.valueText("damage", 1.3), "1.3x")
		expect.equal(UpgradesView.valueText("damage", 1), "1.0x")
		expect.equal(UpgradesView.valueText("attackSpeed", 0.55), "0.55s")
		expect.equal(UpgradesView.valueText("moveSpeed", 28), "28")
		expect.equal(UpgradesView.valueText("globalMultiplier", 2), "x2")
		expect.equal(UpgradesView.valueText("globalMultiplier", 1048576), "x" .. NumberFormat.short(N(1048576)))
		-- An Upgrade with no texts still reads.
		expect.equal(UpgradesView.valueText("jetpack", 3), "3")
	end)

	t.test("one row per Upgrade, in Balance's order, now and next", function()
		local data = Schema.default(1)
		Stats.setUpgradeLevel(data, "damage", 3)
		local view = UpgradesView.of(data, "ready")
		local ids = {}
		for _, row in view.rows do
			table.insert(ids, row.id)
		end
		expect.equal(table.concat(ids, ","), table.concat(rules.ids(), ","))
		local damage = rowOf(view, "damage")
		expect.equal(damage.name, "Damage")
		expect.equal(damage.level, 3)
		expect.equal(damage.now, UpgradesView.valueText("damage", rules.valueAt("damage", 3)))
		expect.equal(damage.next, UpgradesView.valueText("damage", rules.valueAt("damage", 4)))
		expect.truthy(BigNum.eq(damage.price :: any, rules.costOf("damage", 3) :: any))
	end)

	t.test("buy when the Trophies are enough, poor when not, max at the top", function()
		local data = Schema.default(1)
		local price = rules.costOf("damage", 0) :: any
		Stats.setTrophies(data, price)
		Stats.setUpgradeLevel(data, "moveSpeed", rules.maxLevel("moveSpeed"))
		local view = UpgradesView.of(data, "ready")
		expect.equal(rowOf(view, "damage").state, "buy")
		expect.equal(rowOf(view, "globalMultiplier").state, "poor")
		local top = rowOf(view, "moveSpeed")
		expect.equal(top.state, "max")
		expect.equal(top.next, nil)
		expect.equal(top.price, nil)
		expect.truthy(BigNum.eq(view.trophies, price))
	end)

	t.test("nothing can be bought while the data cannot change", function()
		local data = Schema.default(1)
		Stats.setTrophies(data, BigNum.new(1, 300))
		for _, row in UpgradesView.of(data, "paused").rows do
			expect.equal(row.state, "wait")
		end
	end)

	t.test("a level above a lowered maximum shows as the maximum", function()
		local data = Schema.default(1)
		Stats.setUpgradeLevel(data, "attackSpeed", 999)
		local row = rowOf(UpgradesView.of(data, "ready"), "attackSpeed")
		expect.equal(row.level, rules.maxLevel("attackSpeed"))
		expect.equal(row.state, "max")
	end)

	t.test("a new Upgrade row shows with no texts of its own", function()
		local custom = Upgrades.new({
			{ id = "jump", levels = 2, effect = { kind = "add", from = 50, to = 60 }, price = { { at = 50, stage = 1 }, { at = 60, stage = 2 } } },
		})
		local data = Schema.default(1)
		local view = UpgradesView.of(data, "ready", custom)
		expect.equal(#view.rows, 1)
		expect.equal(view.rows[1].name, "jump")
		expect.equal(view.rows[1].now, "50")
		expect.equal(view.rows[1].next, "55")
	end)

	-- Panel ---------------------------------------------------------------------

	t.test("the panel draws every row: level, values, price and button colour", function()
		local UpgradesPanel = require(client.ui.UpgradesPanel)
		local panel = UpgradesPanel.build()
		local data = Schema.default(1)
		Stats.setTrophies(data, rules.costOf("damage", 2) :: any)
		Stats.setUpgradeLevel(data, "damage", 2)
		Stats.setUpgradeLevel(data, "moveSpeed", rules.maxLevel("moveSpeed"))
		local view = UpgradesView.of(data, "ready")
		UpgradesPanel.render(view)
		local rows = UpgradesPanel.rows()
		local count = 0
		for _ in rows do
			count += 1
		end
		expect.equal(count, #rules.ids())
		local damage = rows.damage
		expect.equal(damage.level, "Lv. 2")
		expect.equal(damage.now, rowOf(view, "damage").now)
		expect.equal(damage.next, rowOf(view, "damage").next)
		expect.equal(damage.price, NumberFormat.short(rules.costOf("damage", 2) :: any))
		expect.truthy(damage.gold)
		expect.falsy(rows.globalMultiplier.gold)
		expect.equal(rows.moveSpeed.price, "MAX")
		expect.equal(rows.moveSpeed.next, nil)
		expect.falsy(rows.moveSpeed.gold)
		expect.equal(UpgradesPanel.trophiesText(), NumberFormat.short(Stats.trophiesOf(data)) .. " Trophies")
		-- A new render after buying repaints the same rows.
		Stats.setUpgradeLevel(data, "damage", 3)
		Stats.setTrophies(data, BigNum.ZERO)
		UpgradesPanel.render(UpgradesView.of(data, "ready"))
		expect.equal(UpgradesPanel.rows().damage.level, "Lv. 3")
		expect.falsy(UpgradesPanel.rows().damage.gold)
		panel:Destroy()
	end)

	t.test("only a gold button asks to buy", function()
		local UpgradesPanel = require(client.ui.UpgradesPanel)
		local panel = UpgradesPanel.build()
		local data = Schema.default(1)
		Stats.setTrophies(data, rules.costOf("damage", 0) :: any)
		UpgradesPanel.render(UpgradesView.of(data, "ready"))
		local asked = {}
		UpgradesPanel.onBuy(function(id)
			table.insert(asked, id)
		end)
		-- Activated cannot be fired from a test: press runs the same path.
		UpgradesPanel.press("globalMultiplier") -- grey
		expect.equal(#asked, 0)
		UpgradesPanel.press("damage")
		expect.equal(table.concat(asked, ","), "damage")
		panel:Destroy()
	end)
end

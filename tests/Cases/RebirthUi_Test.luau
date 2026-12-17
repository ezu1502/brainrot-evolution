-- Tests for the Rebirth on the client: the view the panel and the HUD badge
-- show (state/RebirthView, pure) and the panel itself, built off screen.
return function(t)
	local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
	local shared = game:GetService("ReplicatedStorage").Shared
	local RebirthView = require(client.state.RebirthView)
	local RebirthPanel = require(client.ui.RebirthPanel)
	local Theme = require(client.ui.Theme)
	local Schema = require(game:GetService("ServerScriptService").Server.platform.PlayerData.Schema)
	local BigNum = require(shared.core.BigNum)
	local Stats = require(shared.rules.Stats)
	local expect = t.expect

	local N = BigNum.fromNumber

	local function dataWith(power, rebirths)
		local data = Schema.default(1)
		Stats.setPower(data, N(power))
		Stats.setRebirths(data, rebirths)
		return data
	end

	-- View -------------------------------------------------------------------

	t.test("before the first Rebirth: x1 > x2, 0 > 1, Level 5 required", function()
		local view = RebirthView.of(N(187), dataWith(187, 0), "ready")
		expect.equal(view.rebirths, 0)
		expect.equal(view.nextRebirths, 1)
		expect.truthy(BigNum.eq(view.multiplier, N(1)))
		expect.truthy(BigNum.eq(view.nextMultiplier, N(2)))
		expect.equal(view.level, 2)
		expect.equal(view.requiredLevel, 5)
		expect.equal(RebirthView.percentText(view.progress), "42%") -- 187 / 439
		expect.falsy(view.ready)
	end)

	t.test("ready only when the SERVER's Power is enough, and only while ready", function()
		-- Predicted clicks show 100%, but the server has not counted them yet.
		local predicted = RebirthView.of(N(439), dataWith(430, 0), "ready")
		expect.equal(RebirthView.percentText(predicted.progress), "100%")
		expect.falsy(predicted.ready)
		-- The server has it.
		expect.truthy(RebirthView.of(N(439), dataWith(439, 0), "ready").ready)
		-- Paused or loading: never.
		for _, status in { "paused", "loading", "failed" } do
			expect.falsy(RebirthView.of(N(439), dataWith(439, 0), status).ready)
		end
	end)

	t.test("after Rebirths the next requirement and multipliers move on", function()
		local view = RebirthView.of(N(0), dataWith(0, 4), "ready")
		expect.equal(view.requiredLevel, 25)
		expect.truthy(BigNum.eq(view.multiplier, N(5)))
		expect.truthy(BigNum.eq(view.nextMultiplier, N(6)))
		expect.equal(view.level, 0)
		expect.equal(RebirthView.percentText(view.progress), "0%")
	end)

	t.test("the percent rounds down, so 100% means really there", function()
		expect.equal(RebirthView.percentText(0), "0%")
		expect.equal(RebirthView.percentText(0.999), "99%")
		expect.equal(RebirthView.percentText(1), "100%")
		expect.equal(RebirthView.percentText(1.5), "100%")
	end)

	-- Panel ------------------------------------------------------------------

	local function find(root, path)
		local node = root
		for _, name in path do
			node = node:FindFirstChild(name, false)
			assert(node, `missing {name} in {table.concat(path, ".")}`)
		end
		return node
	end

	t.test("the panel shows the view: cards, bar, and a locked button with the Level", function()
		local panel = RebirthPanel.build()
		RebirthPanel.show(RebirthView.of(N(187), dataWith(187, 0), "ready"), false)
		local body = find(panel, { "Body" })
		expect.equal(find(body, { "Compare", "Multiplier", "Values", "Before" }).Text, "x1")
		expect.equal(find(body, { "Compare", "Multiplier", "Values", "After" }).Text, "x2")
		expect.equal(find(body, { "Compare", "Rebirths", "Values", "Before" }).Text, "0")
		expect.equal(find(body, { "Compare", "Rebirths", "Values", "After" }).Text, "1")
		expect.equal(find(body, { "Progress", "Labels", "Level" }).Text, "Lvl. 2 / 5")
		expect.equal(find(body, { "Progress", "Labels", "Percent" }).Text, "42%")
		local confirm = find(body, { "ConfirmHalo", "Confirm" })
		expect.equal(find(confirm, { "Text" }).Text, "Reach Level 5")
		expect.equal(confirm.BackgroundColor3, Theme.colors.disabled)
		expect.equal(find(body, { "ConfirmHalo" }).BackgroundTransparency, 1)
		panel:Destroy()
	end)

	t.test("Auto Rebirth's chip: the price, then ON / OFF once owned (Phase 9)", function()
		local Labels = require(shared.content.Labels)
		local Store = require(client.platform.Store)
		local panel = RebirthPanel.build()
		RebirthPanel.setAuto(false, false)
		expect.equal(RebirthPanel.autoText(), Store.priceText("autoRebirth"))
		RebirthPanel.setAuto(true, false)
		expect.equal(RebirthPanel.autoText(), Labels.rebirthPanel.autoOff)
		RebirthPanel.setAuto(true, true)
		expect.equal(RebirthPanel.autoText(), Labels.rebirthPanel.autoOn)
		panel:Destroy()
	end)

	t.test("ready: REBIRTH! with the halo, and the confirmation reaches the handler", function()
		local panel = RebirthPanel.build()
		local confirmed = 0
		RebirthPanel.onConfirm(function()
			confirmed += 1
		end)
		RebirthPanel.show(RebirthView.of(N(452), dataWith(452, 0), "ready"), false)
		local confirm = find(panel, { "Body", "ConfirmHalo", "Confirm" })
		expect.equal(find(confirm, { "Text" }).Text, "REBIRTH!")
		expect.equal(confirm.BackgroundColor3, Theme.colors.magenta)
		expect.equal(find(panel, { "Body", "ConfirmHalo" }).BackgroundTransparency, 0)
		-- While a request is on its way the button waits.
		RebirthPanel.show(RebirthView.of(N(452), dataWith(452, 0), "ready"), true)
		expect.equal(find(confirm, { "Text" }).Text, "...")
		expect.equal(confirmed, 0)
		panel:Destroy()
	end)

	t.test("Skip and Auto Rebirth exist, findable by id, with no action yet", function()
		local panel = RebirthPanel.build()
		expect.truthy(RebirthPanel.button("skipRebirth") ~= nil)
		expect.truthy(RebirthPanel.button("autoRebirth") ~= nil)
		expect.equal(RebirthPanel.button("nope"), nil)
		panel:Destroy()
	end)
end

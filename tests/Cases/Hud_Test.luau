-- Tests for the HUD shell: it builds from HudLayout (off screen), every
-- button is findable by id, and the centre stack takes pieces by slot.
return function(t)
	local ui = game:GetService("StarterPlayer").StarterPlayerScripts.Client.ui
	local Hud = require(ui.Hud)
	local HudLayout = require(ui.HudLayout)
	local expect = t.expect

	local function layoutIds()
		local ids = { HudLayout.teleport.item.id, HudLayout.center.multiplier.id, "menuToggle" }
		for _, group in { HudLayout.corner.items, HudLayout.menu.items, HudLayout.center.purchases.items, HudLayout.side.items } do
			for _, item in group do
				table.insert(ids, item.id)
			end
		end
		table.sort(ids)
		return ids
	end

	t.test("every layout button is built and findable by id, once", function()
		local gui = Hud.build()
		local ids = layoutIds()
		local built = Hud.ids()
		expect.equal(#built, #ids)
		for index, id in ids do
			expect.equal(built[index], id)
			local button = Hud.button(id)
			expect.truthy(button and button:IsA("GuiButton"))
		end
		gui:Destroy()
	end)

	t.test("counters, chips and badges take new text by id", function()
		local gui = Hud.build()
		for _, id in { "rebirths", "trophies", "multiplier", "rebirth.badge", "opAuto.chip", "autoClick.chip" } do
			Hud.setText(id, "42")
		end
		expect.throws(function()
			Hud.setText("nope", "1")
		end)
		gui:Destroy()
	end)

	t.test("the centre stack orders mounted pieces by slot", function()
		local gui = Hud.build()
		local power = Instance.new("Frame")
		Hud.mount("power", power)
		expect.equal(power.LayoutOrder, table.find(HudLayout.center.slots, "power"))
		expect.truthy(power.Parent ~= nil)
		expect.throws(function()
			Hud.mount("nowhere", Instance.new("Frame"))
		end)
		gui:Destroy()
	end)

	t.test("auto clicks land at varied spots inside their area", function()
		local ClickFeedback = require(ui.ClickFeedback)
		local area = require(ui.Theme).effects.autoArea
		local size = Vector2.new(1000, 600)
		local seen, distinct = {}, 0
		for _ = 1, 200 do
			local spot = ClickFeedback.spot(size)
			expect.truthy(spot.X >= area.Min.X * size.X and spot.X <= area.Max.X * size.X)
			expect.truthy(spot.Y >= area.Min.Y * size.Y and spot.Y <= area.Max.Y * size.Y)
			local key = `{math.floor(spot.X / 50)},{math.floor(spot.Y / 50)}`
			if not seen[key] then
				seen[key] = true
				distinct += 1
			end
		end
		expect.truthy(distinct > 15) -- spread out, not piled in one place
	end)

	t.test("layout ids are unique and every tile has an icon", function()
		local seen = {}
		for _, id in layoutIds() do
			expect.falsy(seen[id])
			seen[id] = true
		end
		for _, group in { HudLayout.counters.items, HudLayout.corner.items, HudLayout.menu.items } do
			for _, item in group do
				expect.truthy(item.icon and (item.icon.emoji or item.icon.image))
			end
		end
	end)
end

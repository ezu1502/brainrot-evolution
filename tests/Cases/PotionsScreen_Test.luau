-- Tests for the potions on screen (Phase 8, step 2): what the pills show
-- (client state/PotionsView) and the HUD piece built off screen.
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local shared = game:GetService("ReplicatedStorage").Shared
	local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
	local Schema = require(server.platform.PlayerData.Schema)
	local Labels = require(shared.content.Labels)
	local Potions = require(shared.rules.Potions)
	local Stats = require(shared.rules.Stats)
	local PotionsView = require(client.state.PotionsView)
	local expect = t.expect

	local rules = Potions.default

	t.test("the clock reads minutes and seconds, and hours when there are", function()
		expect.equal(PotionsView.clock(0), "0:00")
		expect.equal(PotionsView.clock(59.2), "1:00") -- rounds up: never 0:00 while running
		expect.equal(PotionsView.clock(750), "12:30")
		expect.equal(PotionsView.clock(3725), "1:02:05")
	end)

	t.test("only the potions still running, in Balance order, counted down since the data came", function()
		local data = Schema.default(1)
		expect.equal(#PotionsView.active(data, 0), 0)
		Stats.addPotion(data, "luck", 300)
		Stats.addPotion(data, "power", 4)
		local list = PotionsView.active(data, 2)
		expect.equal(#list, 2)
		expect.equal(list[1].kind, "power") -- before luck in Balance
		for _, entry in list do
			expect.equal(entry.left, Stats.potionSecondsOf(data, entry.kind) - 2)
			expect.equal(entry.factor, rules.factorOf(entry.kind))
		end
		local later = PotionsView.active(data, 10) -- the power one ran out
		expect.equal(#later, 1)
		expect.equal(later[1].kind, "luck")
	end)

	t.test("the notice names the potion, its boost and the time added", function()
		local text = PotionsView.granted("luck", 300)
		expect.equal(text, string.format(Labels.potions.granted, Labels.potions.names.luck, "2", Labels.potions.boosts.luck, "5:00"))
	end)

	t.test("the HUD piece shows a pill per potion running and the notice", function()
		local PotionHud = require(client.ui.PotionHud)
		local holder = Instance.new("ScreenGui")
		local rowFrame = Instance.new("Frame")
		rowFrame.Parent = holder
		local toastFrame = Instance.new("Frame")
		toastFrame.Parent = holder
		PotionHud.build(rowFrame, toastFrame)
		local data = Schema.default(1)
		Stats.addPotion(data, "trophy", 90)
		PotionHud.render(PotionsView.active(data, 0))
		expect.equal(PotionHud.texts().pills, "trophy x2 1:30")
		PotionHud.render({})
		expect.equal(PotionHud.texts().pills, "")
		PotionHud.notice("Luck Potion! x2 Luck +5:00")
		expect.equal(PotionHud.texts().notice, "Luck Potion! x2 Luck +5:00")
		holder:Destroy()
	end)
end

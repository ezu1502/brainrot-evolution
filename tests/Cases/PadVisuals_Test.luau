-- Tests for the Training Pad looks: what a pad shows (state/PadView), the
-- decoration of a pad model (world/PadVisuals, on pads built off Workspace),
-- the single way clicks are added and the warnings about wrong pads.
return function(t)
	local ServerStorage = game:GetService("ServerStorage")
	local server = game:GetService("ServerScriptService").Server
	local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
	local shared = game:GetService("ReplicatedStorage").Shared
	local PadView = require(client.state.PadView)
	local PadVisuals = require(client.world.PadVisuals)
	local Theme = require(client.ui.Theme)
	local WorldPads = require(server.platform.WorldPads)
	local Schema = require(server.platform.PlayerData.Schema)
	local BigNum = require(shared.core.BigNum)
	local Stats = require(shared.rules.Stats)
	local Fixture = require(ServerStorage.UnitTest.Fixtures.TrainingPads)
	local expect = t.expect

	local function dataWith(rebirths)
		local data = Schema.default(1)
		Stats.setRebirths(data, rebirths)
		return data
	end

	t.test("a pad shows its multiplier and the Rebirths it needs", function()
		local locked = PadView.of(1, 1)
		expect.equal(locked.multiplierText, "X3 POWER")
		expect.equal(locked.rebirthsText, "2 Rebirths")
		expect.falsy(locked.unlocked)
		expect.truthy(PadView.of(1, 2).unlocked)
		expect.equal(PadView.of(7, 0).multiplierText, "X1.5K POWER")
		expect.equal(PadView.of(12, 0).multiplierText, "X1M POWER")
		expect.equal(PadView.of(12, 0).rebirthsText, "500 Rebirths")
		expect.equal(PadView.of(13, 999), nil)
	end)

	t.test("the passive gain per second follows Rebirths and pad", function()
		expect.equal(PadView.rateText(dataWith(3), 1), "+36/s") -- x4 x3, 3 a second
		expect.equal(PadView.rateText(dataWith(5), 2), "+108/s") -- x6 x6
	end)

	t.test("clicks of any source are added the same way", function()
		local data = dataWith(3)
		Stats.addClicks(data, 1)
		expect.truthy(BigNum.eq(Stats.powerOf(data), BigNum.fromNumber(4)))
		Stats.addClicks(data, 5, 1)
		expect.truthy(BigNum.eq(Stats.powerOf(data), BigNum.fromNumber(64)))
		Stats.addClicks(data, 2, 2) -- locked pad: only the Rebirths
		expect.truthy(BigNum.eq(Stats.powerOf(data), BigNum.fromNumber(72)))
	end)

	local function build()
		local folder = Fixture.build(ServerStorage, CFrame.new(0, 200, 0))
		return folder, folder.TrainingPad_01
	end

	t.test("decorating: floating text, static texts hidden, surface by state", function()
		local folder, model = build()
		local decoration = PadVisuals.decorate(model)
		expect.equal(decoration.index, 1)
		local surface = model.Visual.Surface
		decoration.update(0, false)
		local text = surface.PadText
		expect.equal(text.Multiplier.Text, "X3 POWER")
		expect.equal(text.Rebirths.Text, "2 Rebirths")
		expect.equal(text.RebirthsGlow1.Text, "2 Rebirths")
		expect.equal(text.RebirthsGlow1:FindFirstChildOfClass("UIStroke").Color, Theme.pads.lockedGlow)
		expect.equal(surface.Color, Theme.pads.lockedSurface)
		-- The map's own number and plaque are hidden.
		expect.falsy(surface.Label.Enabled)
		expect.falsy(model.Visual.Plaque.Label.Enabled)
		expect.equal(model.Visual.Plaque.Transparency, 1)

		decoration.update(2, false)
		expect.equal(text.RebirthsGlow1:FindFirstChildOfClass("UIStroke").Color, Theme.pads.unlockedGlow)
		expect.equal(surface.Color, Theme.pads.unlockedSurface)
		folder:Destroy()
	end)

	t.test("only the unlocked pad the player is on pulses and sparks", function()
		local folder, model = build()
		local decoration = PadVisuals.decorate(model)
		local surface = model.Visual.Surface
		decoration.update(0, true) -- standing on a locked pad
		expect.falsy(surface.PadPulse.Enabled)
		expect.falsy(surface.PadSparks.Enabled)
		decoration.update(2, true)
		expect.truthy(surface.PadPulse.Enabled)
		expect.truthy(surface.PadSparks.Enabled)
		-- The rings grow from the centre outwards and fade.
		local ring = surface.PadPulse.Ring1
		decoration.animate(Theme.pads.pulsePeriod * 0.25)
		local small, faint = ring.Size.X.Scale, ring.BackgroundTransparency
		decoration.animate(Theme.pads.pulsePeriod * 0.75)
		expect.truthy(ring.Size.X.Scale > small)
		expect.truthy(ring.BackgroundTransparency > faint)
		decoration.update(2, false)
		expect.falsy(surface.PadPulse.Enabled)
		decoration.destroy()
		expect.equal(surface:FindFirstChild("PadText"), nil)
		expect.equal(surface:FindFirstChild("PadSparks"), nil)
		folder:Destroy()
	end)

	t.test("a model that is not a pad of the table is left alone", function()
		local folder, model = build()
		model:SetAttribute("Index", 99)
		expect.equal(PadVisuals.decorate(model), nil)
		expect.truthy(model.Visual.Plaque.Label.Enabled)
		expect.equal(PadVisuals.decorate(Instance.new("Model")), nil)
		folder:Destroy()
	end)

	t.test("wrong pads in the world are reported", function()
		local folder = build()
		expect.equal(#WorldPads.problems(12, folder), 0)
		folder.TrainingPad_02:SetAttribute("Index", 1) -- twice
		folder.TrainingPad_03:SetAttribute("Index", 13) -- not in the table
		folder.TrainingPad_03.Anchors.PadZone:Destroy()
		local problems = WorldPads.problems(12, folder)
		expect.equal(#problems, 3)
		local all = table.concat(problems, "\n")
		for _, part in { "already used", "not a pad of the table", "no PadZone" } do
			expect.truthy(string.find(all, part, 1, true) ~= nil)
		end
		folder:Destroy()
	end)
end

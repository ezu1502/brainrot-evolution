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

		decoration.update(5, false) -- unlocked, but pad 2 is the best now
		expect.equal(text.RebirthsGlow1:FindFirstChildOfClass("UIStroke").Color, Theme.pads.unlockedGlow)
		expect.equal(surface.Color, Theme.pads.unlockedSurface)
		expect.falsy(text.Best.Visible)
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

	t.test("the best unlocked pad is the highest one reached", function()
		local Pads = require(shared.rules.Pads)
		expect.equal(Pads.default.bestUnlocked(0), nil)
		expect.equal(Pads.default.bestUnlocked(2), 1)
		expect.equal(Pads.default.bestUnlocked(9), 2)
		expect.equal(Pads.default.bestUnlocked(100000), 12)
		expect.truthy(PadView.of(2, 5).best)
		expect.falsy(PadView.of(1, 5).best)
		expect.falsy(PadView.of(1, 0).best)
	end)

	t.test("the best pad is gold, with the BEST tag, and ranks first", function()
		local folder, model = build()
		local decoration = PadVisuals.decorate(model)
		local surface = model.Visual.Surface
		decoration.update(2, false)
		expect.equal(surface.Color, Theme.pads.bestSurface)
		expect.equal(surface.PadText.Multiplier.TextColor3, Theme.pads.bestText)
		expect.truthy(surface.PadText.Best.Visible)
		expect.equal(surface.PadText.Best.Text.Text, "BEST")
		expect.equal(decoration.textRank(), PadView.RANK.best)
		decoration.update(5, false)
		expect.equal(decoration.textRank(), PadView.RANK.other)
		decoration.update(5, true) -- standing on it
		expect.equal(decoration.textRank(), PadView.RANK.standingOn)
		folder:Destroy()
	end)

	t.test("fading lowers every part of the text and restores it", function()
		local folder, model = build()
		local decoration = PadVisuals.decorate(model)
		decoration.update(0, false)
		local text = model.Visual.Surface.PadText
		local halo = text.RebirthsGlow1:FindFirstChildOfClass("UIStroke")
		local normal = halo.Transparency
		decoration.setFade(0.75)
		expect.truthy(math.abs(text.Multiplier.TextTransparency - 0.75) < 1e-6)
		expect.truthy(halo.Transparency > normal)
		decoration.setFade(0)
		expect.equal(text.Multiplier.TextTransparency, 0)
		expect.truthy(math.abs(halo.Transparency - normal) < 1e-6)
		-- The halo copies show only their stroke, faded or not.
		expect.equal(text.RebirthsGlow1.TextTransparency, 1)
		folder:Destroy()
	end)

	t.test("overlapping texts: best first, then the pad stood on, then the nearer", function()
		local limits = { toFade = 0.12, toStayFaded = 0.04 }
		local HERE, BEST = PadView.RANK.standingOn, PadView.RANK.best
		local function text(key, x, distance, rank, faded)
			return { key = key, rect = Rect.new(x, 0, x + 100, 40), distance = distance, rank = rank or 0, faded = faded or false }
		end
		local function names(list)
			local result = {}
			for key in PadView.faded(list, limits) do
				table.insert(result, key)
			end
			table.sort(result)
			return table.concat(result, ",")
		end
		expect.equal(names({ text("near", 0, 10), text("far", 200, 50) }), "")
		expect.equal(names({ text("far", 50, 50), text("near", 0, 10) }), "far")
		-- A ranked one wins even from behind; the best also over the pad stood on.
		expect.equal(names({ text("near", 0, 10), text("best", 50, 50, BEST) }), "near")
		expect.equal(names({ text("near", 0, 10), text("here", 50, 50, HERE) }), "near")
		expect.equal(names({ text("here", 0, 10, HERE), text("best", 50, 50, BEST) }), "here")
		expect.equal(names({ text("here", 0, 10, HERE), text("best", 200, 50, BEST) }), "")
		-- Faded, the pad stood on no longer covers others for them.
		expect.equal(names({ text("here", 0, 10, HERE), text("best", 80, 50, BEST), text("c", -60, 30) }), "here")
		-- c only overlaps the faded b, not the clear a: it stays readable.
		expect.equal(names({ text("a", 0, 10), text("b", 60, 20), text("c", 130, 30) }), "b")
		-- A small overlap does not start a fade, but keeps one going.
		expect.equal(names({ text("near", 0, 10), text("far", 92, 50) }), "")
		expect.equal(names({ text("near", 0, 10), text("far", 92, 50, 0, true) }), "far")
	end)

	t.test("where a text is on screen: smaller with distance, none behind", function()
		local extent = Vector2.new(10, 4)
		local near = PadView.textRect(Vector3.new(500, 300, 20), extent, 70, 720)
		local far = PadView.textRect(Vector3.new(500, 300, 40), extent, 70, 720)
		expect.truthy(math.abs(near.Width - 2 * far.Width) < 1e-3)
		expect.truthy(math.abs((near.Min.X + near.Max.X) / 2 - 500) < 1e-3)
		expect.truthy(math.abs(near.Width / near.Height - 2.5) < 1e-3)
		expect.equal(PadView.textRect(Vector3.new(500, 300, -5), extent, 70, 720), nil)
		-- The outline and glow spill: a margin grows every side.
		local grown = PadView.textRect(Vector3.new(500, 300, 20), extent, 70, 720, 6)
		expect.truthy(math.abs(grown.Width - near.Width - 12) < 1e-3)
		expect.truthy(math.abs(grown.Height - near.Height - 12) < 1e-3)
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

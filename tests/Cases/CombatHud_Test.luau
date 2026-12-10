-- Tests for the client's fighting pieces: the Stage panel and strike buttons
-- (ui/CombatHud, built off screen) and the right-click tap (input/StrikeInput).
return function(t)
	local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
	local Hud = require(client.ui.Hud)
	local CombatHud = require(client.ui.CombatHud)
	local StrikeInput = require(client.input.StrikeInput)
	local expect = t.expect

	local function build()
		local gui = Hud.build()
		CombatHud.build()
		return gui
	end

	t.test("hidden outside a Stage, shown with its number inside", function()
		local gui = build()
		local panel = gui:FindFirstChild("StagePanel") :: Frame
		local strikes = gui:FindFirstChild("Strikes") :: Frame
		expect.truthy(panel and strikes)
		expect.falsy(panel.Visible)
		expect.falsy(strikes.Visible)
		CombatHud.setStage(3)
		expect.truthy(panel.Visible)
		expect.truthy(strikes.Visible)
		expect.equal((panel:FindFirstChild("Title", true) :: TextLabel).Text, "STAGE 3")
		CombatHud.setStage(nil)
		expect.falsy(panel.Visible)
		gui:Destroy()
	end)

	t.test("one pip per enemy, the defeated ones grey", function()
		local gui = build()
		local row = gui:FindFirstChild("Pips", true) :: Frame
		local function colours()
			local alive, defeated = 0, 0
			for _, pip in row:GetChildren() do
				if pip:IsA("Frame") and pip.Visible then
					if pip.BackgroundColor3 == Color3.fromHex("FF4D4D") then
						alive += 1
					else
						defeated += 1
					end
				end
			end
			return alive, defeated
		end
		CombatHud.setEnemies(7, 7)
		expect.equal(select(1, colours()), 7)
		CombatHud.setEnemies(4, 7)
		local alive, defeated = colours()
		expect.equal(alive, 4)
		expect.equal(defeated, 3)
		CombatHud.setEnemies(5, 5) -- a smaller horde hides the extra pips
		alive, defeated = colours()
		expect.equal(alive + defeated, 5)
		gui:Destroy()
	end)

	t.test("the wait darkens the button and shows the seconds", function()
		local gui = build()
		local button = CombatHud.button("heavy")
		local shade = button:FindFirstChild("Cooldown") :: Frame
		local seconds = button:FindFirstChild("Seconds") :: TextLabel
		CombatHud.setCooldown("heavy", 1.4, 2.8)
		expect.near(shade.Size.Y.Scale, 0.5, 1e-6)
		expect.equal(seconds.Text, "1.4")
		CombatHud.setCooldown("heavy", 0, 2.1)
		expect.equal(shade.Size.Y.Scale, 0)
		expect.equal(seconds.Text, "")
		expect.truthy(CombatHud.button("light"):IsA("GuiButton"))
		gui:Destroy()
	end)

	t.test("the health bar shows inside a Stage, with the numbers and recovery", function()
		local BigNum = require(game:GetService("ReplicatedStorage").Shared.core.BigNum)
		local gui = build()
		local bar = gui:FindFirstChild("Health", true) :: Frame
		expect.truthy(bar ~= nil)
		expect.falsy(bar.Visible)
		CombatHud.setStage(1)
		expect.truthy(bar.Visible)
		CombatHud.setHealth(BigNum.fromNumber(35), BigNum.fromNumber(70), true)
		local fill = bar:FindFirstChild("Fill") :: Frame
		expect.near(fill.Size.X.Scale, 0.5, 1e-9)
		expect.equal((bar:FindFirstChild("Value", true) :: TextLabel).Text, "35 / 70")
		expect.equal((bar:FindFirstChild("Regen", true) :: TextLabel).Text, "+15%/s")
		CombatHud.setHealth(BigNum.fromNumber(7), BigNum.fromNumber(70), false)
		expect.equal((bar:FindFirstChild("Regen", true) :: TextLabel).Text, "")
		expect.equal(fill.BackgroundColor3, Color3.fromHex("FF4D4D")) -- low
		CombatHud.setStage(nil)
		expect.falsy(bar.Visible)
		gui:Destroy()
	end)

	t.test("the You Died screen offers the three choices", function()
		local DeathScreen = require(client.ui.DeathScreen)
		local gui = DeathScreen.build()
		expect.falsy(gui.Enabled)
		DeathScreen.show(3, 4)
		expect.truthy(gui.Enabled)
		expect.equal((gui:FindFirstChild("Subtitle", true) :: TextLabel).Text, "Stage 3  -  4 enemies left")
		for _, choice in { "return", "revive", "clear" } do
			expect.truthy(DeathScreen.button(choice :: any) ~= nil)
		end
		DeathScreen.hide()
		expect.falsy(gui.Enabled)
		gui:Destroy()
	end)

	t.test("a cleared Stage reads CLEAR on the panel", function()
		local gui = build()
		local title = gui:FindFirstChild("Title", true) :: TextLabel
		CombatHud.setStage(2)
		CombatHud.markCleared(3) -- another Stage: nothing changes
		expect.equal(title.Text, "STAGE 2")
		CombatHud.markCleared(2)
		expect.equal(title.Text, "STAGE 2 CLEAR")
		CombatHud.setStage(2, true)
		expect.equal(title.Text, "STAGE 2 CLEAR")
		gui:Destroy()
	end)

	t.test("a run locks Rebirth and hides TELEPORT, and gives them back", function()
		local gui = Hud.build()
		local rebirth = Hud.button("rebirth") :: GuiButton
		local colour = rebirth.BackgroundColor3
		local badge = rebirth:FindFirstChild("Badge") :: TextLabel
		Hud.setLocked("rebirth", true)
		Hud.setVisible("teleport", false)
		expect.falsy((Hud.button("teleport") :: GuiButton).Visible)
		Hud.setVisible("teleport", true)
		expect.truthy((Hud.button("teleport") :: GuiButton).Visible)
		Hud.setLocked("teleport", true)
		expect.truthy(Hud.isLocked("rebirth"))
		expect.truthy(Hud.isLocked("teleport"))
		expect.truthy(rebirth.BackgroundColor3 ~= colour)
		expect.truthy(rebirth:FindFirstChild("Lock") ~= nil)
		expect.falsy(badge.Visible) -- the % badge makes room for the lock
		Hud.setLocked("rebirth", true) -- twice changes nothing
		Hud.setLocked("rebirth", false)
		expect.falsy(Hud.isLocked("rebirth"))
		expect.equal(rebirth.BackgroundColor3, colour)
		expect.equal(rebirth:FindFirstChild("Lock"), nil)
		expect.truthy(badge.Visible)
		expect.throws(function()
			Hud.setLocked("nope", true)
		end)
		gui:Destroy()
	end)

	t.test("the banners say what was cleared and what was paid", function()
		local BigNum = require(game:GetService("ReplicatedStorage").Shared.core.BigNum)
		local Banner = require(client.ui.Banner)
		local gui = Banner.build()
		Banner.stageClear(3, BigNum.fromNumber(26), 4)
		local title, subtitle, chip = Banner.texts()
		expect.equal(title, "STAGE 3 CLEAR!")
		expect.equal(subtitle, "Stage 4 unlocked  -  Return Pad: +26 Trophies")
		expect.equal(chip, nil)
		expect.truthy(gui.Enabled)
		Banner.stageClear(10, BigNum.fromNumber(1000), nil)
		title, subtitle = Banner.texts()
		expect.equal(subtitle, "Return Pad: +1K Trophies")
		Banner.trophies(BigNum.fromNumber(52), 3, 2)
		title, subtitle, chip = Banner.texts()
		expect.equal(title, "+52")
		expect.equal(subtitle, "TROPHIES")
		expect.equal(chip, "Stage 3  -  Return Pad x2")
		gui:Destroy()
	end)

	t.test("a Return Pad shows its reward once its Stage is cleared in the run", function()
		local RouteVisuals = require(client.world.RouteVisuals)
		RouteVisuals.set(true, {})
		expect.equal(RouteVisuals.padText(3, 1), "🔒")
		RouteVisuals.set(true, { [3] = true })
		expect.equal(RouteVisuals.padText(3, 1), "+26")
		expect.equal(RouteVisuals.padText(3, 2), "+52")
		expect.equal(RouteVisuals.padText(3, 10), "+260")
		expect.equal(RouteVisuals.padText(4, 1), "🔒")
		RouteVisuals.set(false, {})
	end)

	t.test("the boss bar shows the boss's health and hides when it falls", function()
		local BigNum = require(game:GetService("ReplicatedStorage").Shared.core.BigNum)
		local gui = build()
		local region = gui:FindFirstChild("BossBar") :: Frame
		expect.truthy(region ~= nil)
		expect.falsy(region.Visible)
		CombatHud.setStage(10)
		CombatHud.setBoss(BigNum.fromNumber(4.5e6), BigNum.fromNumber(7.6e6))
		expect.truthy(region.Visible)
		expect.equal((region:FindFirstChild("Value", true) :: TextLabel).Text, "4.5M / 7.6M")
		expect.equal((region:FindFirstChild("Caption", true) :: TextLabel).Text, "BOSS")
		local fill = region:FindFirstChild("Fill", true) :: Frame
		expect.near(fill.Size.X.Scale, 4.5 / 7.6, 1e-6)
		CombatHud.setBoss(BigNum.ZERO, BigNum.fromNumber(7.6e6))
		expect.falsy(region.Visible)
		CombatHud.setBoss(BigNum.fromNumber(1), BigNum.fromNumber(2))
		CombatHud.setStage(nil) -- leaving the Stage hides it too
		expect.falsy(region.Visible)
		gui:Destroy()
	end)

	t.test("the boss banner stands for the Stage clear one", function()
		local BigNum = require(game:GetService("ReplicatedStorage").Shared.core.BigNum)
		local Banner = require(client.ui.Banner)
		local gui = Banner.build()
		Banner.bossDefeated(BigNum.fromNumber(343), 10, BigNum.fromNumber(687))
		local title, subtitle, chip = Banner.texts()
		expect.equal(title, "BOSS DEFEATED!")
		expect.equal(subtitle, "+343 Trophies now")
		expect.equal(chip, "Stage 10 clear  -  Return Pad: +687 Trophies")
		expect.truthy(Banner.showsBoss(10))
		expect.falsy(Banner.showsBoss(3))
		Banner.trophies(BigNum.fromNumber(687), 10, 1)
		expect.falsy(Banner.showsBoss(10)) -- replaced
		gui:Destroy()
	end)

	t.test("a quick right-click without moving is a tap; a drag is not", function()
		local here = Vector2.new(400, 300)
		expect.truthy(StrikeInput.isTap(10, 10.1, here, here))
		expect.truthy(StrikeInput.isTap(10, 10.1, here, here + Vector2.new(3, 3)))
		expect.falsy(StrikeInput.isTap(10, 10 + StrikeInput.TAP_TIME + 0.05, here, here))
		expect.falsy(StrikeInput.isTap(10, 10.1, here, here + Vector2.new(StrikeInput.TAP_MOVE, 0)))
	end)
end

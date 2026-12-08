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

	t.test("a quick right-click without moving is a tap; a drag is not", function()
		local here = Vector2.new(400, 300)
		expect.truthy(StrikeInput.isTap(10, 10.1, here, here))
		expect.truthy(StrikeInput.isTap(10, 10.1, here, here + Vector2.new(3, 3)))
		expect.falsy(StrikeInput.isTap(10, 10 + StrikeInput.TAP_TIME + 0.05, here, here))
		expect.falsy(StrikeInput.isTap(10, 10.1, here, here + Vector2.new(StrikeInput.TAP_MOVE, 0)))
	end)
end

-- Tests for the bubbles on screen (ui/BubbleLayer), built off screen.
return function(t)
	local ui = game:GetService("StarterPlayer").StarterPlayerScripts.Client.ui
	local BubbleLayer = require(ui.BubbleLayer)
	local Theme = require(ui.Theme)
	local Balance = require(game:GetService("ReplicatedStorage").Shared.config.Balance)
	local expect = t.expect

	local function inZone(position)
		for _, zone in Theme.bubbles.zones do
			local x, y = position.X.Scale, position.Y.Scale
			if x >= zone.Min.X and x <= zone.Max.X and y >= zone.Min.Y and y <= zone.Max.Y then
				return true
			end
		end
		return false
	end

	t.test("every bubble type of Balance has its own look", function()
		for _, entry in Balance.bubbles.types do
			expect.truthy(Theme.bubbles.styles[entry.multiplier] ~= nil)
		end
	end)

	t.test("a bubble shows its multiplier, size and colour, in the side zones", function()
		local gui = BubbleLayer.build()
		for id, multiplier in { 2, 3, 5, 10 } do
			BubbleLayer.add(id, multiplier, 5.5, 0)
			local holder = gui:FindFirstChild(`Bubble{id}`)
			local style = Theme.bubbles.styles[multiplier]
			expect.equal(holder.Size, UDim2.fromOffset(style.size, style.size))
			expect.equal(holder.Button.BackgroundColor3, style.color)
			expect.equal(holder.Button.Multiplier.Text, `x{multiplier}`)
			expect.equal(holder:FindFirstChild("Glow") ~= nil, multiplier == 10)
			expect.truthy(inZone(holder.Position))
		end
		gui:Destroy()
	end)

	t.test("bubbles keep apart from each other", function()
		local gui = BubbleLayer.build()
		for round = 1, 20 do
			BubbleLayer.clear()
			for id = 1, 3 do
				BubbleLayer.add(round * 10 + id, 2, 5.5, 0)
			end
			local spots = {}
			for _, holder in gui:GetChildren() do
				local p = holder.Position
				table.insert(spots, Vector2.new(p.X.Scale, p.Y.Scale) * Theme.referenceSize)
			end
			expect.equal(#spots, 3)
			for i = 1, 3 do
				for j = i + 1, 3 do
					expect.truthy((spots[i] - spots[j]).Magnitude > 86) -- not overlapping
				end
			end
		end
		gui:Destroy()
	end)

	t.test("it floats, blinks near the end and vanishes", function()
		local gui = BubbleLayer.build()
		BubbleLayer.add(1, 5, 5.5, 0)
		local holder = gui.Bubble1
		BubbleLayer.update(1)
		local steady = holder.Button.BackgroundTransparency
		expect.truthy(math.abs(steady - Theme.bubbles.transparency) < 1e-6)
		expect.truthy(math.abs(holder.Position.Y.Offset) <= Theme.bubbles.floatHeight)
		-- In the last 1.5 s it alternates between faded and steady.
		local seen = {}
		for step = 0, 20 do
			BubbleLayer.update(4.2 + step * 0.05)
			seen[holder.Button.BackgroundTransparency > steady + 0.1] = true
		end
		expect.truthy(seen[true] and seen[false])
		BubbleLayer.update(5.5)
		expect.equal(gui:FindFirstChild("Bubble1"), nil)
		gui:Destroy()
	end)

	t.test("a press reaches the handler; popping removes it and shows the gain", function()
		local gui = BubbleLayer.build()
		local pressed = {}
		BubbleLayer.onPress(function(id, multiplier)
			table.insert(pressed, `{id}:{multiplier}`)
			BubbleLayer.pop(id, "+60")
		end)
		BubbleLayer.add(7, 5, 5.5, 0)
		BubbleLayer.press(7)
		BubbleLayer.press(7) -- already gone
		expect.equal(table.concat(pressed, " "), "7:5")
		expect.equal(gui:FindFirstChild("Bubble7"), nil)
		expect.equal(gui.PopGain.Text, "+60")
		expect.truthy(gui:FindFirstChild("PopRing") ~= nil)
		gui:Destroy()
	end)

	t.test("clearing removes them all", function()
		local gui = BubbleLayer.build()
		BubbleLayer.add(1, 2, 5.5, 0)
		BubbleLayer.add(2, 3, 5.5, 0)
		BubbleLayer.clear()
		expect.equal(#gui:GetChildren(), 0)
		gui:Destroy()
	end)
end

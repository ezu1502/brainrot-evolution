-- Contract tests for ReplicatedStorage.Shared.world.DayCycle (cosmetic day/night).
return function(t)
	local DayCycle = require(game:GetService("ReplicatedStorage").Shared.world.DayCycle)
	local expect = t.expect

	local MINUTE = 60

	local function sameColor(a, b)
		return math.abs(a.R - b.R) < 1e-4 and math.abs(a.G - b.G) < 1e-4 and math.abs(a.B - b.B) < 1e-4
	end

	local function expectSample(actual, expected, label)
		for group, values in expected do
			for property, value in values do
				local got = actual[group][property]
				local ok = if typeof(value) == "Color3" then sameColor(got, value) else math.abs(got - value) < 1e-4
				if not ok then
					error(string.format("%s: %s.%s expected %s, got %s", label, group, property, tostring(value), tostring(got)), 2)
				end
			end
		end
	end

	-- Largest property jump between two samples: colours as 0..1 channels,
	-- numbers relative to their size (bloom Size goes up to 26).
	local function distance(a, b)
		local worst = 0
		for group, values in a do
			for property, value in values do
				local other = b[group][property]
				if typeof(value) == "Color3" then
					worst = math.max(worst, math.abs(value.R - other.R), math.abs(value.G - other.G), math.abs(value.B - other.B))
				elseif property ~= "ClockTime" then
					local x, y = value :: number, other :: number
					worst = math.max(worst, math.abs(x - y) / math.max(1, math.abs(x), math.abs(y)))
				end
			end
		end
		return worst
	end

	t.test("the phases fill one cycle and map to the planned clock times", function()
		local total = 0
		for _, phase in DayCycle.PHASES do
			total += phase.minutes * MINUTE
		end
		expect.equal(total, DayCycle.CYCLE_SECONDS)
		expect.near(DayCycle.clockAt(0), 5.2, 1e-9)
		expect.near(DayCycle.clockAt(3 * MINUTE), 9, 1e-9)
		expect.near(DayCycle.clockAt(16 * MINUTE), 15.8, 1e-9)
		expect.near(DayCycle.clockAt(19 * MINUTE), 18.7, 1e-9)
		expect.near(DayCycle.clockAt(24 * MINUTE), 5.2, 1e-9)
	end)

	t.test("the night is about a fifth of the cycle", function()
		local night = 0
		for _, phase in DayCycle.PHASES do
			if phase.name == "Night" then
				night = phase.minutes * MINUTE
			end
		end
		expect.near(night / DayCycle.CYCLE_SECONDS, 0.21, 0.02)
	end)

	t.test("the clock only moves forward, wrapping once past midnight", function()
		local previous = DayCycle.clockAt(0)
		local wraps = 0
		for second = 1, DayCycle.CYCLE_SECONDS do
			local clock = DayCycle.clockAt(second)
			expect.truthy(clock >= 0 and clock < 24)
			local advance = (clock - previous) % 24
			expect.truthy(advance > 0 and advance < 0.1)
			if clock < previous then
				wraps += 1
			end
			previous = clock
		end
		expect.equal(wraps, 1)
	end)

	t.test("the same server time gives the same clock for every player", function()
		local now = 1_765_000_000.25
		-- The clock depends only on the position inside the cycle.
		expect.near(DayCycle.clockAt(now), DayCycle.clockAt(now % DayCycle.CYCLE_SECONDS), 1e-6)
		expect.near(DayCycle.clockAt(now + DayCycle.CYCLE_SECONDS), DayCycle.clockAt(now), 1e-6)
		-- Two clients whose server clocks differ by 100 ms see almost the same sky.
		expect.truthy((DayCycle.clockAt(now + 0.1) - DayCycle.clockAt(now)) % 24 < 0.01)
	end)

	t.test("every keyframe sets the same properties", function()
		local reference = DayCycle.KEYFRAMES.Noon
		for name, key in DayCycle.KEYFRAMES do
			for group, values in reference do
				for property in values do
					if key[group][property] == nil then
						error(string.format("%s lacks %s.%s", name, group, property))
					end
				end
				for property in key[group] do
					if values[property] == nil then
						error(string.format("%s has extra %s.%s", name, group, property))
					end
				end
			end
		end
	end)

	t.test("midday and midnight match their keyframes", function()
		expectSample(DayCycle.sample(13.5), DayCycle.KEYFRAMES.Noon, "13:30")
		expectSample(DayCycle.sample(22), DayCycle.KEYFRAMES.Night, "22:00")
		expectSample(DayCycle.sample(2), DayCycle.KEYFRAMES.Night, "02:00")
		expect.equal(DayCycle.sample(13.5).lighting.ClockTime, 13.5)
	end)

	t.test("the light changes gradually, without jumps", function()
		-- One in-game minute apart, no property may jump noticeably.
		local step = 1 / 60
		local previous = DayCycle.sample(0)
		local clock = step
		while clock < 24 do
			local current = DayCycle.sample(clock)
			local jump = distance(previous, current)
			if jump > 0.05 then
				error(string.format("jump of %.3f at %.3f", jump, clock))
			end
			previous = current
			clock += step
		end
	end)

	t.test("the night keeps a floor of light for legibility", function()
		local night = DayCycle.KEYFRAMES.Night.lighting
		local ambient = night.Ambient
		expect.truthy((ambient.R + ambient.G + ambient.B) / 3 >= 0.25)
		expect.truthy(night.ExposureCompensation >= 0.3)
	end)

	t.test("the Stage light is fixed and equals the identity's daytime", function()
		local a, b = DayCycle.stage(), DayCycle.stage()
		expectSample(a, b, "stage")
		expectSample(a, DayCycle.KEYFRAMES.Noon, "stage vs noon")
		expect.equal(a.lighting.ClockTime, DayCycle.STAGE_CLOCK)
	end)

	t.test("mix returns the ends at 0 and 1 and does not change its inputs", function()
		local night, noon = DayCycle.sample(22), DayCycle.sample(13.5)
		expectSample(DayCycle.mix(night, noon, 0), night, "t=0")
		expectSample(DayCycle.mix(night, noon, 1), noon, "t=1")
		expectSample(night, DayCycle.KEYFRAMES.Night, "input untouched")
	end)

	-- Runs stepWeight until it reaches `goal`; returns the steps taken and the weight after each one.
	local function fade(start, goal, dt, fadeSeconds)
		local weight, history = start, {}
		for _ = 1, 10_000 do
			if weight == goal then
				break
			end
			weight = DayCycle.stepWeight(weight, goal, dt, fadeSeconds)
			table.insert(history, weight)
		end
		return history
	end

	t.test("stepWeight: entering takes the fade duration, linearly, and ends exactly at 1", function()
		-- Exact binary fractions (step = 0.25 / 2 = 0.125): exactly 8 steps.
		local exact = fade(0, 1, 0.25, 2)
		expect.equal(#exact, 8)
		expect.equal(exact[3], 0.375)
		expect.equal(exact[#exact], 1)
		-- With the real values the sum of steps carries rounding error, so it may take one extra step.
		local history = fade(0, 1, 0.1, 1.5)
		expect.truthy(#history == 15 or #history == 16)
		expect.equal(history[#history], 1)
		expect.near(history[5], 5 * 0.1 / 1.5, 1e-9)
		expect.near(DayCycle.stepWeight(0, 1, 0.75, 1.5), 0.5, 1e-9) -- halfway after half the time
	end)

	t.test("stepWeight: the fade lasts the same time whatever the frame time", function()
		for _, dt in { 1 / 60, 0.1, 0.25, 0.5 } do
			local history = fade(0, 1, dt, 1.5)
			local seconds = #history * dt
			-- Never shorter than the fade; at most a couple of frames longer (rounding).
			expect.truthy(seconds >= 1.5 - 1e-9 and seconds <= 1.5 + 2 * dt)
		end
	end)

	t.test("stepWeight: leaving mirrors entering (symmetry)", function()
		local entering, leaving = fade(0, 1, 0.1, 1.5), fade(1, 0, 0.1, 1.5)
		expect.equal(#entering, #leaving)
		for i = 1, #entering - 1 do
			expect.near(entering[i], 1 - leaving[i], 1e-9)
		end
		expect.equal(leaving[#leaving], 0)
	end)

	t.test("stepWeight: stays within 0..1 and never overshoots, even with huge or zero steps", function()
		expect.equal(DayCycle.stepWeight(0, 1, 10, 1.5), 1)
		expect.equal(DayCycle.stepWeight(1, 0, 10, 1.5), 0)
		expect.equal(DayCycle.stepWeight(0.4, 1, 0, 1.5), 0.4)
		expect.equal(DayCycle.stepWeight(1, 1, 0.1, 1.5), 1)
		expect.equal(DayCycle.stepWeight(0, 0, 0.1, 1.5), 0)
		for _, history in { fade(0, 1, 0.07, 1.5), fade(1, 0, 0.07, 1.5) } do
			for _, weight in history do
				expect.truthy(weight >= 0 and weight <= 1)
			end
		end
	end)

	t.test("stepWeight: reversing midway continues from the current weight without a jump", function()
		local weight = 0
		for _ = 1, 6 do
			weight = DayCycle.stepWeight(weight, 1, 0.1, 1.5)
		end
		local reversed = DayCycle.stepWeight(weight, 0, 0.1, 1.5)
		expect.near(weight - reversed, 0.1 / 1.5, 1e-9)
		expect.truthy(reversed > 0 and reversed < weight)
	end)

	t.test("stepWeight: a fade time of zero or less jumps straight to the goal", function()
		expect.equal(DayCycle.stepWeight(0, 1, 0.1, 0), 1)
		expect.equal(DayCycle.stepWeight(1, 0, 0, -1), 0)
	end)

	t.test("insideBox: inside, on every edge, and just outside every face", function()
		local cframe, half = CFrame.new(), Vector3.new(10, 5, 20)
		expect.truthy(DayCycle.insideBox(cframe, half, Vector3.new(0, 0, 0)))
		expect.truthy(DayCycle.insideBox(cframe, half, Vector3.new(9, -4, 19)))
		for _, edge in { Vector3.new(10, 0, 0), Vector3.new(-10, 0, 0), Vector3.new(0, 5, 0), Vector3.new(0, -5, 0), Vector3.new(0, 0, 20), Vector3.new(0, 0, -20), Vector3.new(10, 5, 20), Vector3.new(-10, -5, -20) } do
			expect.truthy(DayCycle.insideBox(cframe, half, edge))
		end
		for _, outside in { Vector3.new(10.01, 0, 0), Vector3.new(-10.01, 0, 0), Vector3.new(0, 5.01, 0), Vector3.new(0, -5.01, 0), Vector3.new(0, 0, 20.01), Vector3.new(0, 0, -20.01) } do
			expect.falsy(DayCycle.insideBox(cframe, half, outside))
		end
	end)

	t.test("insideBox: far away and beyond only one axis are outside", function()
		local cframe, half = CFrame.new(), Vector3.new(10, 5, 20)
		expect.falsy(DayCycle.insideBox(cframe, half, Vector3.new(500, 500, 500)))
		expect.falsy(DayCycle.insideBox(cframe, half, Vector3.new(0, 0, 1000)))
		expect.falsy(DayCycle.insideBox(cframe, half, Vector3.new(0, 100, 0))) -- above the room
		expect.falsy(DayCycle.insideBox(cframe, half, Vector3.new(0, -100, 0))) -- below the floor
		expect.falsy(DayCycle.insideBox(cframe, half, Vector3.new(11, 1, 1)))
	end)

	t.test("insideBox: follows the box when it is moved and rotated", function()
		local half = Vector3.new(10, 5, 20)
		local moved = CFrame.new(100, 10, -200)
		expect.truthy(DayCycle.insideBox(moved, half, Vector3.new(100, 10, -200)))
		expect.truthy(DayCycle.insideBox(moved, half, Vector3.new(110, 15, -220)))
		expect.falsy(DayCycle.insideBox(moved, half, Vector3.new(0, 0, 0)))
		-- Turned 90 degrees about Y, the long side runs along X.
		local turned = CFrame.new(0, 0, 0) * CFrame.Angles(0, math.pi / 2, 0)
		expect.truthy(DayCycle.insideBox(turned, half, Vector3.new(15, 0, 0)))
		expect.falsy(DayCycle.insideBox(turned, half, Vector3.new(0, 0, 15)))
		expect.falsy(DayCycle.insideBox(turned, half, Vector3.new(25, 0, 0)))
	end)

	-- Shortest signed difference between two clock readings, in hours.
	local function clockStep(previous, current)
		return ((current - previous + 12) % 24) - 12
	end

	t.test("sweepHours: a real sweep goes forward, a small miss retreats a little", function()
		expect.near(DayCycle.sweepHours(0.8, 14), 13.2, 1e-9) -- night -> day: sunrise
		expect.near(DayCycle.sweepHours(22, 14), 16, 1e-9) -- night -> day through midnight
		expect.near(DayCycle.sweepHours(14, 22), 8, 1e-9) -- day -> night: sunset
		expect.equal(DayCycle.sweepHours(14, 14), 0)
		expect.near(DayCycle.sweepHours(15, 14), -1, 1e-9) -- just past the target: short way back
		expect.near(DayCycle.sweepHours(18.7, 14), -4.7, 1e-9)
		expect.near(DayCycle.sweepHours(13, 14), 1, 1e-9)
	end)

	t.test("sweepHours: the limit between retreating and sweeping forward", function()
		local limit = 24 - DayCycle.MAX_RETREAT
		expect.near(DayCycle.sweepHours(14, 14 + limit), limit, 1e-9) -- exactly at the limit: forward
		expect.truthy(DayCycle.sweepHours(14, 14 + limit + 0.1) < 0) -- just beyond: retreat
		expect.near(DayCycle.sweepHours(14, 14 + limit + 0.1), -(DayCycle.MAX_RETREAT - 0.1), 1e-9)
	end)

	t.test("sweepHours: always lands on the target and never spins through almost a whole day", function()
		for tenth = 0, 239 do
			local from = tenth / 10
			for _, to in { 14, 5.2, 0, 22.5 } do
				local hours = DayCycle.sweepHours(from, to)
				expect.truthy(hours >= -DayCycle.MAX_RETREAT - 1e-9 and hours <= 24 - DayCycle.MAX_RETREAT + 1e-9)
				expect.near(clockStep(from + hours, to), 0, 1e-9) -- (from + hours) is the target, modulo 24
			end
		end
	end)

	t.test("sweepClock: starts at the plaza clock and ends at the Stage clock, both ways", function()
		for _, plaza in { 0.8, 7, 13.5, 15, 19, 22 } do
			expect.near(clockStep(DayCycle.sweepClock(plaza, 14, 0, true), plaza), 0, 1e-9)
			expect.near(clockStep(DayCycle.sweepClock(plaza, 14, 1, true), 14), 0, 1e-9)
			expect.near(clockStep(DayCycle.sweepClock(plaza, 14, 1, false), 14), 0, 1e-9)
			expect.near(clockStep(DayCycle.sweepClock(plaza, 14, 0, false), plaza), 0, 1e-9)
		end
		expect.near(DayCycle.sweepClock(0.8, 14, 0.5, true), 7.4, 1e-9) -- halfway through the sunrise
	end)

	t.test("sweepClock: the sun moves forward in time, entering and leaving", function()
		for _, plaza in { 0.8, 2, 5.5, 7, 9, 12, 13.5, 22, 23.5 } do
			for _, entering in { true, false } do
				local from, to = if entering then plaza else 14, if entering then 14 else plaza
				local forward = DayCycle.sweepHours(from, to) >= 0
				local previous = DayCycle.sweepClock(plaza, 14, if entering then 0 else 1, entering)
				for step = 1, 100 do
					local progress = if entering then step / 100 else 1 - step / 100
					local current = DayCycle.sweepClock(plaza, 14, progress, entering)
					local moved = clockStep(previous, current)
					if forward then
						expect.truthy(moved >= -1e-9)
					else
						expect.truthy(moved <= 1e-9)
					end
					expect.truthy(current >= 0 and current < 24)
					previous = current
				end
			end
		end
	end)

	t.test("sweepClock: entering at night is a sunrise and leaving at night is a sunset", function()
		-- Night in the plaza (22:00): entering runs 22 -> 24 -> 14, leaving runs 14 -> 22.
		local entering = DayCycle.sweepClock(22, 14, 0.25, true)
		expect.near(entering, (22 + 16 * 0.25) % 24, 1e-9) -- 2:00, past midnight, still moving forward
		local leaving = DayCycle.sweepClock(22, 14, 0.75, false)
		expect.near(leaving, 14 + 8 * 0.25, 1e-9) -- 16:00, the afternoon heading to dusk
	end)

	t.test("sweepClock: entering and leaving together close a full forward lap (or return to the start)", function()
		for tenth = 0, 239 do
			local plaza = tenth / 10
			local total = DayCycle.sweepHours(plaza, 14) + DayCycle.sweepHours(14, plaza)
			-- 0 or 24 hours; compare on the circle, as rounding can give 23.999...
			expect.near(clockStep(0, total), 0, 1e-9)
		end
	end)
end

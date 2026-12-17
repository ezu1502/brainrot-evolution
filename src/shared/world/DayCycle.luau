--!strict
--[[
	Day/night cycle of the plaza: pure functions, no instances, no state.

	Purely cosmetic. Nothing in the game may read this cycle to decide
	progression, rewards, difficulty, movement, spawns or what is available.

	All players see the same sky because the clock comes from the server
	time (workspace:GetServerTimeNow() on the client). One real cycle lasts
	CYCLE_SECONDS and is split into four phases of different lengths, so the
	night is short while the sun still moves continuously.

	The lighting is a blend of four keyframes (night, dawn, noon, sunset)
	along the in-game clock. Noon matches the daytime lighting saved in the
	map by tools/mapbuild/blockout.luau (identity I1 "Piazza in festa").
	Stage rooms use STAGE, a fixed light, whatever the time.

	It also holds the two pure calculations the client needs for the Stage
	fade (stepWeight, insideBox), so they can be tested without Roblox
	instances; DayNight only calls them.
]]

export type Group = { [string]: number | Color3 }
export type Sample = {
	lighting: Group,
	atmosphere: Group,
	bloom: Group,
	sunRays: Group,
	grading: Group,
	clouds: Group, -- Roblox's volumetric clouds (Terrain.Clouds), Phase 11
}

local DayCycle = {}

DayCycle.CYCLE_SECONDS = 24 * 60

-- Real minutes of each phase and the clock span it covers, in order.
local PHASES = {
	{ name = "Dawn", minutes = 3, from = 5.2, to = 9 },
	{ name = "Day", minutes = 13, from = 9, to = 15.8 },
	{ name = "Sunset", minutes = 3, from = 15.8, to = 18.7 },
	{ name = "Night", minutes = 5, from = 18.7, to = 24 + 5.2 },
}
DayCycle.PHASES = PHASES

type Raw = { [string]: { [string]: number | string } }

local function build(raw: Raw): Sample
	local out = {}
	for group, values in raw do
		local converted: Group = {}
		for property, value in values do
			converted[property] = if type(value) == "string" then Color3.fromHex(value) else value
		end
		out[group] = table.freeze(converted)
	end
	return table.freeze(out) :: any
end

-- Keyframes. Every keyframe has exactly the same properties.
local KEY: { [string]: Sample } = {
	Night = build({
		lighting = {
			Brightness = 0.6, Ambient = "4E4A74", OutdoorAmbient = "64608E", ColorShift_Top = "9AA6FF",
			ExposureCompensation = 0.45, EnvironmentDiffuseScale = 0.5, EnvironmentSpecularScale = 0.6,
		},
		-- Phase 11 (user, 2026-12-17): a clear starry night, violet glow low
		-- on the horizon, no clouds.
		atmosphere = { Density = 0.3, Offset = 0.12, Color = "6A4FC0", Decay = "1A1445", Glare = 0, Haze = 1 },
		bloom = { Intensity = 0.9, Size = 26, Threshold = 1.15 },
		sunRays = { Intensity = 0, Spread = 0.5 },
		grading = { Saturation = 0.1, Contrast = 0.1, Brightness = 0, TintColor = "EEF0FF" },
		clouds = { Cover = 0, Density = 0, Color = "3A3560" },
	}),
	Dawn = build({
		lighting = {
			Brightness = 2, Ambient = "86727A", OutdoorAmbient = "A08A92", ColorShift_Top = "FFC4A0",
			ExposureCompensation = 0.1, EnvironmentDiffuseScale = 0.8, EnvironmentSpecularScale = 0.5,
		},
		atmosphere = { Density = 0.3, Offset = 0.15, Color = "FFC9A8", Decay = "8A5A7E", Glare = 1.2, Haze = 1.5 },
		bloom = { Intensity = 0.45, Size = 22, Threshold = 1.6 },
		sunRays = { Intensity = 0.14, Spread = 0.65 },
		grading = { Saturation = 0.08, Contrast = 0.08, Brightness = 0.02, TintColor = "FFF0E8" },
		clouds = { Cover = 0.6, Density = 0.75, Color = "E8B8C4" },
	}),
	Noon = build({
		-- Phase 11 (user, 2026-12-17: sky_7 and sky_8): an "other world" day,
		-- not a generic blue one: mauve clouds, a golden sun glow, a soft
		-- rosy horizon. The clouds carry the mauve themselves, as the sun is
		-- high at noon.
		lighting = {
			Brightness = 2.7, Ambient = "77736E", OutdoorAmbient = "97928A", ColorShift_Top = "FFE7A8",
			ExposureCompensation = -0.15, EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 0.5,
		},
		atmosphere = { Density = 0.3, Offset = 0.2, Color = "F2C46B", Decay = "6B4A66", Glare = 2.2, Haze = 1.2 },
		bloom = { Intensity = 0.3, Size = 18, Threshold = 2.2 },
		sunRays = { Intensity = 0.18, Spread = 0.7 },
		grading = { Saturation = 0.08, Contrast = 0.14, Brightness = 0, TintColor = "FFF6E8" },
		clouds = { Cover = 0.66, Density = 0.8, Color = "B497B6" },
	}),
	Sunset = build({
		lighting = {
			Brightness = 2.2, Ambient = "8A5E58", OutdoorAmbient = "A06E62", ColorShift_Top = "FF8A45",
			ExposureCompensation = 0.05, EnvironmentDiffuseScale = 0.7, EnvironmentSpecularScale = 0.6,
		},
		atmosphere = { Density = 0.34, Offset = 0.15, Color = "FFB060", Decay = "7A3A6E", Glare = 2, Haze = 2 },
		bloom = { Intensity = 0.55, Size = 24, Threshold = 1.4 },
		sunRays = { Intensity = 0.2, Spread = 0.75 },
		grading = { Saturation = 0.12, Contrast = 0.12, Brightness = 0, TintColor = "FFE9D4" },
		clouds = { Cover = 0.66, Density = 0.8, Color = "E8A08A" },
	}),
}
DayCycle.KEYFRAMES = table.freeze(KEY)

-- Clock -> keyframe; between two entries the keyframes are blended.
local TIMELINE: { { clock: number, key: string } } = {
	{ clock = 0, key = "Night" },
	{ clock = 5.2, key = "Night" },
	{ clock = 6.9, key = "Dawn" },
	{ clock = 9, key = "Noon" },
	{ clock = 15.8, key = "Noon" },
	{ clock = 17.3, key = "Sunset" },
	{ clock = 18.7, key = "Night" },
	{ clock = 24, key = "Night" },
}

local GROUPS = { "lighting", "atmosphere", "bloom", "sunRays", "grading", "clouds" }

local function smoothstep(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
DayCycle.smoothstep = smoothstep

local function lerp(a: number | Color3, b: number | Color3, t: number): number | Color3
	if typeof(a) == "Color3" and typeof(b) == "Color3" then
		return a:Lerp(b, t)
	end
	local x, y = a :: number, b :: number
	return x + (y - x) * t
end

-- Blends two samples property by property (t = 0 gives a, t = 1 gives b).
function DayCycle.mix(a: Sample, b: Sample, t: number): Sample
	local out = {}
	for _, group in GROUPS do
		local ga, gb = (a :: any)[group] :: Group, (b :: any)[group] :: Group
		local mixed: Group = {}
		for property, value in ga do
			mixed[property] = lerp(value, gb[property], t)
		end
		out[group] = mixed
	end
	return out :: any
end

-- In-game clock (0..24) for a server time in seconds.
function DayCycle.clockAt(serverTime: number): number
	local seconds = serverTime % DayCycle.CYCLE_SECONDS
	for _, phase in PHASES do
		local length = phase.minutes * 60
		if seconds < length then
			return (phase.from + (phase.to - phase.from) * seconds / length) % 24
		end
		seconds -= length
	end
	return PHASES[1].from
end

-- Lighting for a clock time. sample(clock).lighting.ClockTime == clock.
function DayCycle.sample(clock: number): Sample
	clock = clock % 24
	local a, b, t = TIMELINE[1], TIMELINE[2], 0
	for i = 1, #TIMELINE - 1 do
		if clock >= TIMELINE[i].clock and clock <= TIMELINE[i + 1].clock then
			a, b = TIMELINE[i], TIMELINE[i + 1]
			t = (clock - a.clock) / math.max(1e-6, b.clock - a.clock)
			break
		end
	end
	local result = DayCycle.mix(KEY[a.key], KEY[b.key], smoothstep(t))
	result.lighting.ClockTime = clock
	return result
end

-- One step of the Stage fade. `weight` is how much of the Stage light is
-- applied (0 = plaza cycle, 1 = fixed Stage light); it moves toward `goal`
-- by dt / fadeSeconds, so the full fade takes fadeSeconds and never overshoots.
function DayCycle.stepWeight(weight: number, goal: number, dt: number, fadeSeconds: number): number
	if fadeSeconds <= 0 then
		return goal
	end
	local step = dt / fadeSeconds
	if goal > weight then
		return math.min(goal, weight + step)
	end
	return math.max(goal, weight - step)
end

-- Whether `position` lies inside the box centred at `cframe` with half-sizes
-- `half`, edges included. The box may be rotated.
function DayCycle.insideBox(cframe: CFrame, half: Vector3, position: Vector3): boolean
	local p = cframe:PointToObjectSpace(position)
	return math.abs(p.X) <= half.X and math.abs(p.Y) <= half.Y and math.abs(p.Z) <= half.Z
end

-- Largest sun retreat (in clock hours) that sweepClock accepts. Going back
-- more than this would mean the sun is just past its target, and moving
-- forward instead would spin it through almost a whole day in a second.
DayCycle.MAX_RETREAT = 6

-- Signed hours the sun moves from `from` to `to`: forward (positive, below
-- 24 - MAX_RETREAT) for a real sweep, or a short retreat (negative, at most
-- MAX_RETREAT) when `to` is only a little behind `from`.
function DayCycle.sweepHours(from: number, to: number): number
	local forward = (to - from) % 24
	if forward > 24 - DayCycle.MAX_RETREAT then
		return forward - 24
	end
	return forward
end

-- Sun position while the Stage fade runs, so the sky moves forward in time on
-- the way in and on the way out (a sunrise or sunset time-lapse). `progress`
-- is the smoothed fade weight: 0 = plaza clock, 1 = Stage clock. Entering
-- sweeps plaza -> Stage; leaving sweeps Stage -> plaza, each its own arc.
-- Only the sun moves this way; the colour blend is unaffected.
function DayCycle.sweepClock(plazaClock: number, stageClock: number, progress: number, entering: boolean): number
	if entering then
		return (plazaClock + DayCycle.sweepHours(plazaClock, stageClock) * progress) % 24
	end
	return (stageClock + DayCycle.sweepHours(stageClock, plazaClock) * (1 - progress)) % 24
end

-- Fixed light of the Stage rooms: the identity's daytime, sun at 14:00.
DayCycle.STAGE_CLOCK = 14
function DayCycle.stage(): Sample
	return DayCycle.sample(DayCycle.STAGE_CLOCK)
end

return table.freeze(DayCycle)

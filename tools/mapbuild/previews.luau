--!nocheck
--[[
	Brainrot Evolution - day/night preview in Studio (session only).
	tools/mapbuild/previews.luau

	Defines _G.BrainrotPreviews.setTime(clock): blends the lighting keyframes for
	a ClockTime, the same way the future client script will. setTime(13.5) puts
	back the daytime lighting written by blockout.luau. Touches Lighting only;
	nothing here saves the place.
]]

local Lighting = game:GetService("Lighting")
assert(workspace:GetAttribute("BrainrotMapWorkingCopy") == "map/brainrot-world.rbxl", "previews: not the map working copy")

local KEY = {
	Night = {
		lighting = { Brightness = 0.6, Ambient = "4E4A74", OutdoorAmbient = "64608E", ColorShift_Top = "9AA6FF",
			ExposureCompensation = 0.45, EnvironmentDiffuseScale = 0.5, EnvironmentSpecularScale = 0.6 },
		atmosphere = { Density = 0.3, Offset = 0.15, Color = "2C2B58", Decay = "17162F", Glare = 0, Haze = 1 },
		bloom = { Intensity = 0.9, Size = 26, Threshold = 1.15 },
		sunRays = { Intensity = 0, Spread = 0.5 },
		grading = { Saturation = 0.1, Contrast = 0.1, Brightness = 0, TintColor = "EEF0FF" },
	},
	Dawn = {
		lighting = { Brightness = 2, Ambient = "86727A", OutdoorAmbient = "A08A92", ColorShift_Top = "FFC4A0",
			ExposureCompensation = 0.1, EnvironmentDiffuseScale = 0.8, EnvironmentSpecularScale = 0.5 },
		atmosphere = { Density = 0.3, Offset = 0.1, Color = "FFC9A8", Decay = "D6A6B8", Glare = 0.5, Haze = 1.5 },
		bloom = { Intensity = 0.45, Size = 22, Threshold = 1.6 },
		sunRays = { Intensity = 0.1, Spread = 0.6 },
		grading = { Saturation = 0.08, Contrast = 0.04, Brightness = 0.02, TintColor = "FFF0E8" },
	},
	-- Same values blockout.luau writes for the daytime of identity I1.
	Noon = {
		lighting = { Brightness = 2.7, Ambient = "77736E", OutdoorAmbient = "97928A", ColorShift_Top = "FFF0DA",
			ExposureCompensation = -0.15, EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 0.5 },
		atmosphere = { Density = 0.2, Offset = 0, Color = "DCE6EF", Decay = "A9BCD0", Glare = 0.05, Haze = 0.5 },
		bloom = { Intensity = 0.3, Size = 18, Threshold = 2.2 },
		sunRays = { Intensity = 0.04, Spread = 0.5 },
		grading = { Saturation = 0.06, Contrast = 0.06, Brightness = 0, TintColor = "FFFBF4" },
	},
	Sunset = {
		lighting = { Brightness = 2.2, Ambient = "8A5E58", OutdoorAmbient = "A06E62", ColorShift_Top = "FF8A45",
			ExposureCompensation = 0.05, EnvironmentDiffuseScale = 0.7, EnvironmentSpecularScale = 0.6 },
		atmosphere = { Density = 0.34, Offset = 0.12, Color = "FF9A5E", Decay = "B9607A", Glare = 1, Haze = 2 },
		bloom = { Intensity = 0.55, Size = 24, Threshold = 1.4 },
		sunRays = { Intensity = 0.14, Spread = 0.7 },
		grading = { Saturation = 0.14, Contrast = 0.08, Brightness = 0, TintColor = "FFE6D4" },
	},
}
-- ClockTime -> keyframe; between entries the keyframes are blended (smoothstep).
local TIMELINE = {
	{ 0, "Night" }, { 5.2, "Night" }, { 6.9, "Dawn" }, { 9, "Noon" },
	{ 15.8, "Noon" }, { 17.3, "Sunset" }, { 18.7, "Night" }, { 24, "Night" },
}

local function value(v)
	return type(v) == "string" and Color3.fromHex(v) or v
end

local function setTime(clock)
	local a, b, t = TIMELINE[1], TIMELINE[2], 0
	for i = 1, #TIMELINE - 1 do
		if clock >= TIMELINE[i][1] and clock <= TIMELINE[i + 1][1] then
			a, b = TIMELINE[i], TIMELINE[i + 1]
			t = (clock - a[1]) / math.max(1e-6, b[1] - a[1])
			break
		end
	end
	t = t * t * (3 - 2 * t)
	local ka, kb = KEY[a[2]], KEY[b[2]]
	local function mix(group)
		local out = {}
		for p, v in ka[group] do
			local x, y = value(v), value(kb[group][p])
			out[p] = typeof(x) == "Color3" and x:Lerp(y, t) or x + (y - x) * t
		end
		return out
	end
	Lighting.ClockTime = clock
	for p, v in mix("lighting") do
		Lighting[p] = v
	end
	for _, e in Lighting:GetChildren() do
		local values = (e:IsA("Atmosphere") and mix("atmosphere")) or (e:IsA("BloomEffect") and mix("bloom"))
			or (e:IsA("SunRaysEffect") and mix("sunRays")) or (e.Name == "IdentityGrading" and mix("grading")) or nil
		for p, v in values or {} do
			e[p] = v
		end
	end
	return string.format("%s -> %s (%.2f)", a[2], b[2], t)
end

_G.BrainrotPreviews = { setTime = setTime, keys = KEY, timeline = TIMELINE }
return "previews loaded"

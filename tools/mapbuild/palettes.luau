--!nocheck
--[[
	Brainrot Evolution - palette study for stage E2 (session only).
	tools/mapbuild/palettes.luau

	Defines _G.BrainrotPalettes with apply(name) and restore(). The first call
	keeps the E1 colours, materials and lighting in memory; every apply starts
	from that snapshot, and restore() puts it back. Nothing here saves the place.

	Colours are remapped by their E1 value (see tools/mapbuild/blockout.luau),
	by stage stretch, and for a few shared colours by part name.
]]

local Lighting = game:GetService("Lighting")
assert(workspace:GetAttribute("BrainrotMapWorkingCopy") == "map/brainrot-world.rbxl", "palettes: not the map working copy")
local map = assert(workspace:FindFirstChild("Map"), "palettes: Workspace.Map missing")

local function hex(s)
	return Color3.fromHex(s)
end
local function key(c)
	return string.upper(c:ToHex())
end

-- E1 colour -> role.
local GENERIC = {
	["2B1E5C"] = "ground", ["FFF1D6"] = "path", ["00C2FF"] = "trainingAccent", ["7B2FFF"] = "violet",
	["FF2E93"] = "pink", ["7ED321"] = "lime", ["FF6A00"] = "orange", ["E8232F"] = "red",
	["FFC400"] = "gold", ["FFE27A"] = "goldLight", ["0E6F73"] = "facadeA", ["4E2463"] = "facadeB",
	["A8392F"] = "facadeC", ["1B1433"] = "dark", ["3A3552"] = "locked", ["9A97B5"] = "neutral",
	["F4F1FF"] = "white", ["124E52"] = "hedge", ["2A4FC9"] = "trainingLow", ["4A22A8"] = "trainingHigh",
	["A01E63"] = "brainrotLow", ["6E1450"] = "brainrotHigh", ["1E3C8F"] = "trainingFloor",
	["6A1446"] = "brainrotFloor", ["3A2E4A"] = "bossFigure", ["7A0F1E"] = "valance", ["3A1030"] = "stageCircle",
}
-- Facade colours were reused by these parts in E1.
local BY_NAME = {
	Pedestal = "pedestal", PaidNiche = "niche", Cabinet = "cabinet", Tv = "tv",
	NicheBack = "feedbackNiche", NicheSide = "feedbackNiche", Panel = "expansionPanel",
}
local TRECHO = {
	StreetFestival = { floor = "3B1F14", wall = "FF6A00", accent = "E8232F" },
	Backstage = { floor = "1E2A3A", wall = "0E6F73", accent = "7B2FFF" },
	BossRehearsal = { floor = "24101C", wall = "6B1035", accent = "E8232F" },
	MainStage = { floor = "1A0A24", wall = "4A0F2A", accent = "E8232F" },
}
local MATERIAL_ROLE = {
	Centre = "ground", West = "ground", East = "ground", Facade = "facade",
	Floor = "stageFloor", EntryFloor = "stageFloor", SideWall = "stageWall", BackWall = "stageWall",
	FrontWall = "stageWall", EntryWall = "stageWall", Level2 = "terrace", Level3 = "terrace",
	Hedge = "hedge", Curtain = "fabric", CurtainValance = "fabric", Swag = "fabric", Drape = "fabric",
	StallAwning = "fabric", Speaker = "speaker", Carton = "cardboard",
	Main = "path", ToTraining = "path", ToBrainrots = "path", ToShop = "path", ToEggs = "path", ToLeaderboards = "path",
}
local NEON_PARTS = { Surface = true, Ring = true, Top = true, SignBoard = true, Mirante = true, BeaconSign = true, FleeSign = true, Bar = true }

local M = Enum.Material
local THEMES = {}

THEMES.A = {
	name = "Festival ao entardecer",
	colors = {
		ground = "3D3452", path = "F1E2C4", trainingAccent = "3CC6DB", violet = "5D4FC9", pink = "EE5A8F",
		lime = "9CCB45", orange = "EF8A3C", red = "D7473B", gold = "FFC63F", goldLight = "FFE39A",
		facadeA = "2F6268", facadeB = "6B3B5E", facadeC = "B65A3F", dark = "251F33", locked = "4B4660",
		neutral = "B9B3C8", white = "FBF3E6", hedge = "3E7A52",
		trainingLow = "34539E", trainingHigh = "463C93", trainingFloor = "2E4579", trainingRamp = "4C8FB0",
		brainrotLow = "A94571", brainrotHigh = "7A3159", brainrotFloor = "5C2A48", brainrotRamp = "C25A86",
		bossFigure = "3B3046", valance = "6E2230", stageCircle = "3A2333",
		pedestal = "4A3550", niche = "4A3550", cabinet = "4A3550", tv = "9E4E3A", feedbackNiche = "B65A3F", expansionPanel = "4A3550",
	},
	stages = {
		StreetFestival = { floor = "4E3428", wall = "DE7A3F", accent = "C84836" },
		Backstage = { floor = "27343D", wall = "2F6E72", accent = "5D4FC9" },
		BossRehearsal = { floor = "2F1C27", wall = "6E2A45", accent = "D7473B" },
		MainStage = { floor = "4A2C2A", wall = "3D1D2D", accent = "D7473B" },
	},
	materials = {
		default = M.SmoothPlastic, ground = M.Concrete, facade = M.Plaster, stageFloor = M.Concrete,
		bossFloor = M.WoodPlanks, stageWall = M.Plaster, hedge = M.Grass, fabric = M.Fabric,
		speaker = M.Plastic, cardboard = M.Cardboard,
	},
	neon = {},
	lighting = {
		ClockTime = 17.4, Brightness = 2.4, Ambient = "4E4258", OutdoorAmbient = "857485",
		ColorShift_Top = "FFC48A", ExposureCompensation = 0.15, EnvironmentDiffuseScale = 0.6, EnvironmentSpecularScale = 0.4,
	},
	atmosphere = { Density = 0.22, Offset = 0.1, Color = "E8B892", Decay = "6B4E7A", Glare = 0.25, Haze = 0.8 },
	bloom = { Intensity = 0.5, Size = 24, Threshold = 1.4 },
	sunRays = { Intensity = 0.08, Spread = 0.6 },
	grading = { Saturation = 0.05, Contrast = 0.08, Brightness = 0, TintColor = "FFF2E4" },
}

THEMES.B = {
	name = "Praça ensolarada",
	colors = {
		ground = "B9714F", path = "F7ECDA", trainingAccent = "2FA6E8", violet = "4757C4", pink = "F2558E",
		lime = "8CC63F", orange = "F57C3E", red = "E04A3C", gold = "FFC233", goldLight = "FFE08A",
		facadeA = "F3EADD", facadeB = "3E8F94", facadeC = "3E68B0", dark = "2D2938", locked = "7E7A8C",
		neutral = "D3CEDB", white = "FFFFFF", hedge = "4E9A4C",
		trainingLow = "4A7ED1", trainingHigh = "3E5CB5", trainingFloor = "4F86CF", trainingRamp = "7FB8E6",
		brainrotLow = "C24275", brainrotHigh = "962F63", brainrotFloor = "B0436F", brainrotRamp = "D85A8C",
		bossFigure = "4A3F55", valance = "8E2A3A", stageCircle = "5A3240",
		pedestal = "6B5A86", niche = "6B5A86", cabinet = "3E8F94", tv = "2D2938", feedbackNiche = "E36B4E", expansionPanel = "3E68B0",
	},
	stages = {
		StreetFestival = { floor = "9A6B4C", wall = "F08C4F", accent = "E04A3C" },
		Backstage = { floor = "5E6672", wall = "3E8F94", accent = "4757C4" },
		BossRehearsal = { floor = "4D2D38", wall = "9A3352", accent = "E04A3C" },
		MainStage = { floor = "6B4430", wall = "5E1F33", accent = "E04A3C" },
	},
	materials = {
		default = M.SmoothPlastic, ground = M.CeramicTiles, facade = M.Plaster, stageFloor = M.Concrete,
		bossFloor = M.WoodPlanks, stageWall = M.Plaster, hedge = M.Grass, fabric = M.Fabric,
		speaker = M.Plastic, cardboard = M.Cardboard,
	},
	neon = {},
	lighting = {
		ClockTime = 13.2, Brightness = 2.6, Ambient = "6E6E7E", OutdoorAmbient = "8E8E9E",
		ColorShift_Top = "FFF2DC", ExposureCompensation = -0.2, EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 0.6,
	},
	atmosphere = { Density = 0.18, Offset = 0, Color = "DCE7F2", Decay = "9DB5CF", Glare = 0, Haze = 0.3 },
	bloom = { Intensity = 0.3, Size = 18, Threshold = 2.2 },
	sunRays = { Intensity = 0.03, Spread = 0.5 },
	grading = { Saturation = 0.05, Contrast = 0.05, Brightness = 0, TintColor = "FFFFFF" },
}

THEMES.C = {
	name = "Fliperama noturno",
	colors = {
		ground = "1E1C2F", path = "3F3A66", trainingAccent = "2BE3F2", violet = "7357FF", pink = "FF3FA4",
		lime = "A8F53D", orange = "FF8B2D", red = "FF4057", gold = "FFCC33", goldLight = "FFE680",
		facadeA = "23294A", facadeB = "37214D", facadeC = "1E3D48", dark = "120F1C", locked = "2E2B42",
		neutral = "8E8AAE", white = "ECEAFF", hedge = "1F4A42",
		trainingLow = "22306A", trainingHigh = "2C2366", trainingFloor = "1C2752", trainingRamp = "2A6E8E",
		brainrotLow = "5C1D4F", brainrotHigh = "43163C", brainrotFloor = "3A1535", brainrotRamp = "8A2A6E",
		bossFigure = "2A2238", valance = "4A0F22", stageCircle = "2A0F22",
		pedestal = "2B2240", niche = "2B2240", cabinet = "2B2240", tv = "1A1828", feedbackNiche = "3A2350", expansionPanel = "2B2240",
	},
	stages = {
		StreetFestival = { floor = "241A1A", wall = "A8512E", accent = "FF8B2D" },
		Backstage = { floor = "161F2A", wall = "1E5560", accent = "7357FF" },
		BossRehearsal = { floor = "1C0F17", wall = "4C1630", accent = "FF4057" },
		MainStage = { floor = "1A0F16", wall = "30101E", accent = "FF4057" },
	},
	materials = {
		default = M.SmoothPlastic, ground = M.Asphalt, facade = M.Concrete, stageFloor = M.Concrete,
		bossFloor = M.WoodPlanks, stageWall = M.Concrete, hedge = M.Grass, fabric = M.Fabric,
		speaker = M.Plastic, cardboard = M.Cardboard,
	},
	neon = { trainingAccent = true, pink = true, lime = true, gold = true, goldLight = true },
	lighting = {
		ClockTime = 20.8, Brightness = 1.2, Ambient = "5A5494", OutdoorAmbient = "6E68B0",
		ColorShift_Top = "8A7CFF", ExposureCompensation = 0.7, EnvironmentDiffuseScale = 0.5, EnvironmentSpecularScale = 0.8,
	},
	atmosphere = { Density = 0.32, Offset = 0.2, Color = "3E3172", Decay = "1A1433", Glare = 0, Haze = 1.2 },
	bloom = { Intensity = 0.9, Size = 28, Threshold = 1.1 },
	sunRays = { Intensity = 0, Spread = 0.5 },
	grading = { Saturation = 0.12, Contrast = 0.12, Brightness = 0, TintColor = "ECE6FF" },
}

-- Harmony variants (second round): palette B with a neutral ground, neutral
-- sign boards carrying the zone colour in the text, no purple, and stone
-- instead of cobalt on the facades.
local function derive(base, name, changes)
	local t = table.clone(base)
	t.name = name
	t.colors = table.clone(base.colors)
	for k, v in changes.colors do
		t.colors[k] = v
	end
	t.materials = table.clone(base.materials)
	for k, v in changes.materials or {} do
		t.materials[k] = v
	end
	t.byName = changes.byName
	t.zoneParts = changes.zoneParts
	t.signText = changes.signText
	return t
end

local SHARED = { violet = "355A9E", facadeC = "B7A48C" }
local function withShared(colors)
	for k, v in SHARED do
		colors[k] = colors[k] or v
	end
	return colors
end

THEMES.H1 = derive(THEMES.B, "Pedra quente", {
	colors = withShared({ ground = "9C9184", path = "EFE6D8" }),
	byName = { MedallionRim = "EFE6D8", MedallionBand = "6E665C", MedallionCore = "3E8F94" },
	zoneParts = { SignBoard = { Training = "F3EADD", Brainrots = "F3EADD" } },
	signText = { Training = "2F6FBF", Brainrots = "B23A6C" },
})
THEMES.H2 = derive(THEMES.B, "Areia clara", {
	colors = withShared({ ground = "C4AE8E", path = "F4ECDF" }),
	byName = { MedallionRim = "F4ECDF", MedallionBand = "2D2938", MedallionCore = "3E8F94" },
	zoneParts = { SignBoard = { Training = "2D2938", Brainrots = "2D2938" } },
	signText = { Training = "5BB8F0", Brainrots = "F2649A" },
})
THEMES.H3 = derive(THEMES.B, "Ardósia", {
	colors = withShared({ ground = "4E4A55", path = "E8DFD0" }),
	materials = { ground = M.Slate },
	byName = { MedallionRim = "E8DFD0", MedallionBand = "8A8090", MedallionCore = "3E8F94" },
	zoneParts = { SignBoard = { Training = "F3EADD", Brainrots = "F3EADD" } },
	signText = { Training = "2F6FBF", Brainrots = "B23A6C" },
})

-- Lighting-only keyframe for the day/night study (no colours of its own).
THEMES.Morning = {
	name = "Manhã",
	lighting = {
		ClockTime = 8.2, Brightness = 2.2, Ambient = "6E6A78", OutdoorAmbient = "8C8898",
		ColorShift_Top = "FFE2C0", ExposureCompensation = 0, EnvironmentDiffuseScale = 0.9, EnvironmentSpecularScale = 0.5,
	},
	atmosphere = { Density = 0.2, Offset = 0, Color = "DDE4EE", Decay = "A7B5C9", Glare = 0.1, Haze = 0.5 },
	bloom = { Intensity = 0.3, Size = 18, Threshold = 2.2 },
	sunRays = { Intensity = 0.05, Spread = 0.5 },
	grading = { Saturation = 0.05, Contrast = 0.05, Brightness = 0, TintColor = "FFF8F0" },
}

-- Identity round (third study): three directions from the reference research,
-- compared under the same midday light so only colour and material differ.
local NOON = {
	lighting = {
		ClockTime = 13.5, Brightness = 2.7, Ambient = "77736E", OutdoorAmbient = "97928A",
		ColorShift_Top = "FFF0DA", ExposureCompensation = -0.15, EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 0.5,
	},
	atmosphere = { Density = 0.2, Offset = 0, Color = "DCE6EF", Decay = "A9BCD0", Glare = 0.05, Haze = 0.5 },
	bloom = { Intensity = 0.3, Size = 18, Threshold = 2.2 },
	sunRays = { Intensity = 0.04, Spread = 0.5 },
	grading = { Saturation = 0.06, Contrast = 0.06, Brightness = 0, TintColor = "FFFBF4" },
}
local function identity(def)
	def.neon = {}
	for k, v in NOON do
		def[k] = def[k] or v
	end
	def.materials.default = M.SmoothPlastic
	def.materials.bossFloor = def.materials.bossFloor or M.WoodPlanks
	def.materials.hedge = M.Grass
	def.materials.fabric = M.Fabric
	def.materials.speaker = M.Plastic
	def.materials.cardboard = M.Cardboard
	-- Black speakers (like real ones) leave the red TV as the only Stages accent.
	def.byName.Speaker = def.colors.dark
	def.byName.Cone = def.byName.Cone or "5E5866"
	def.byName.Tweeter = def.byName.Tweeter or "5E5866"
	return def
end

-- I1: Italian piazza on a feast day (travertine, sampietrini, plaster).
THEMES.I1 = identity({
	name = "Piazza in festa",
	colors = {
		ground = "C9B08C", path = "F4EEE3", trainingAccent = "16A9E0", violet = "34497A", pink = "E5338C",
		lime = "8DBF3F", orange = "EE8A32", red = "E0472E", gold = "FFC21C", goldLight = "FFE08A",
		facadeA = "A3B38E", facadeB = "C9724C", facadeC = "E2B45E", dark = "2A2430", locked = "8F877C",
		neutral = "E9E1D3", white = "FFFDF7", hedge = "557F45",
		trainingLow = "4C93D6", trainingHigh = "3A78BC", trainingFloor = "74B3E6", trainingRamp = "A6D2F2",
		brainrotLow = "D65B92", brainrotHigh = "B8467A", brainrotFloor = "E683AE", brainrotRamp = "F2ADCB",
		bossFigure = "4A3F55", valance = "8E2A2A", stageCircle = "6B3A2E",
		pedestal = "F1EADC", niche = "F1EADC", cabinet = "A3B38E", tv = "2A2430", feedbackNiche = "C9724C", expansionPanel = "C9724C",
	},
	stages = {
		StreetFestival = { floor = "9C7A5B", wall = "E2B45E", accent = "E0472E" },
		Backstage = { floor = "5C5852", wall = "7C8E9C", accent = "FFC21C" },
		BossRehearsal = { floor = "4E3030", wall = "9A3434", accent = "FFC21C" },
		MainStage = { floor = "7A5236", wall = "5E1F2A", accent = "FFC21C" },
	},
	materials = { ground = M.Cobblestone, facade = M.Plaster, stageFloor = M.Cobblestone, stageWall = M.Plaster },
	byName = { MedallionRim = "F4EEE3", MedallionBand = "2A2430", MedallionCore = "FFC21C" },
	zoneParts = { SignBoard = { Training = "2A2430", Brainrots = "2A2430" } },
	signText = { Training = "4FB6F0", Brainrots = "F05A9E" },
})

-- I2: sticker/feed look closest to the +1 genre (neutral light, ink, pure accents).
THEMES.I2 = identity({
	name = "Feed adesivo",
	colors = {
		ground = "C8CBD2", path = "FFFFFF", trainingAccent = "1E9BFF", violet = "3A4C8C", pink = "FF3B98",
		lime = "7ED957", orange = "FF8A2B", red = "FF4A3D", gold = "FFC61A", goldLight = "FFE27A",
		facadeA = "F3F4F7", facadeB = "B6BCCB", facadeC = "E4E6EC", dark = "22232E", locked = "9A9DAA",
		neutral = "EEF0F4", white = "FFFFFF", hedge = "5FB86A",
		trainingLow = "3D9BF0", trainingHigh = "2C7FD8", trainingFloor = "66B6F7", trainingRamp = "A7D6FB",
		brainrotLow = "F0559F", brainrotHigh = "D63E87", brainrotFloor = "FF7DB8", brainrotRamp = "FFB0D4",
		bossFigure = "3A3B4A", valance = "B8282E", stageCircle = "4A2A3A",
		pedestal = "FFFFFF", niche = "FFFFFF", cabinet = "22232E", tv = "22232E", feedbackNiche = "FF8A2B", expansionPanel = "B6BCCB",
	},
	stages = {
		StreetFestival = { floor = "6E7280", wall = "FF8A2B", accent = "FF4A3D" },
		Backstage = { floor = "4A4E5A", wall = "3A4C8C", accent = "1E9BFF" },
		BossRehearsal = { floor = "3A2A33", wall = "B8282E", accent = "FFC61A" },
		MainStage = { floor = "2E2530", wall = "7A1E2E", accent = "FFC61A" },
	},
	materials = { ground = M.SmoothPlastic, facade = M.SmoothPlastic, stageFloor = M.SmoothPlastic, stageWall = M.SmoothPlastic },
	byName = { MedallionRim = "FFFFFF", MedallionBand = "22232E", MedallionCore = "FFC61A" },
	zoneParts = { SignBoard = { Training = "22232E", Brainrots = "22232E" } },
	signText = { Training = "3DB0FF", Brainrots = "FF5AA8" },
})

-- I3: surreal riviera/desert of the meme scenes (sand, sea teal, adobe, cactus).
THEMES.I3 = identity({
	name = "Riviera surreal",
	colors = {
		ground = "D9B98A", path = "F3E7D0", trainingAccent = "1FA9C9", violet = "2E5E73", pink = "E44A86",
		lime = "9BBF4A", orange = "EE7F3A", red = "D9483B", gold = "FFC12E", goldLight = "FFE3A0",
		facadeA = "2F8C8C", facadeB = "C46A45", facadeC = "F0E2CC", dark = "2E2A2A", locked = "9A8C78",
		neutral = "EDE2CF", white = "FFFBF2", hedge = "6E8F4E",
		trainingLow = "2E9BB8", trainingHigh = "237F99", trainingFloor = "4FB8CF", trainingRamp = "9ED8E3",
		brainrotLow = "D4607F", brainrotHigh = "B44A68", brainrotFloor = "E58AA0", brainrotRamp = "F2B5C3",
		bossFigure = "4A3F3A", valance = "8E3B2E", stageCircle = "6B3A2E",
		pedestal = "F0E2CC", niche = "F0E2CC", cabinet = "2F8C8C", tv = "2E2A2A", feedbackNiche = "C46A45", expansionPanel = "C46A45",
	},
	stages = {
		StreetFestival = { floor = "B58E62", wall = "C46A45", accent = "D9483B" },
		Backstage = { floor = "6B6258", wall = "2F8C8C", accent = "FFC12E" },
		BossRehearsal = { floor = "4F3328", wall = "8E3B2E", accent = "FFC12E" },
		MainStage = { floor = "7A5236", wall = "5A2A22", accent = "FFC12E" },
	},
	materials = { ground = M.Sandstone, facade = M.Plaster, stageFloor = M.Sandstone, stageWall = M.Plaster },
	byName = { MedallionRim = "F3E7D0", MedallionBand = "2E2A2A", MedallionCore = "FFC12E" },
	zoneParts = { SignBoard = { Training = "2E2A2A", Brainrots = "2E2A2A" } },
	signText = { Training = "4CC7E0", Brainrots = "F06C9C" },
})

-- Snapshot of E1 ---------------------------------------------------------------

local LIGHT_PROPS = {
	"ClockTime", "Brightness", "Ambient", "OutdoorAmbient", "ColorShift_Top", "ColorShift_Bottom",
	"ExposureCompensation", "EnvironmentDiffuseScale", "EnvironmentSpecularScale",
}
local EFFECT_PROPS = {
	Atmosphere = { "Density", "Offset", "Color", "Decay", "Glare", "Haze" },
	BloomEffect = { "Enabled", "Intensity", "Size", "Threshold" },
	SunRaysEffect = { "Enabled", "Intensity", "Spread" },
	DepthOfFieldEffect = { "Enabled" },
}
local GRADING_NAME = "PaletteStudyGrading"

local snap = _G.BrainrotE1Snapshot
if not snap then
	snap = { parts = {}, labels = {}, lighting = {}, effects = {} }
	for _, d in map:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			snap.parts[d] = { d.Color, d.Material }
		elseif d:IsA("TextLabel") then
			snap.labels[d] = d.TextColor3
		end
	end
	for _, p in LIGHT_PROPS do
		snap.lighting[p] = Lighting[p]
	end
	for _, e in Lighting:GetChildren() do
		local props = EFFECT_PROPS[e.ClassName]
		if props then
			local values = {}
			for _, p in props do
				values[p] = e[p]
			end
			snap.effects[e] = values
		end
	end
	_G.BrainrotE1Snapshot = snap
end

local function convert(value)
	return type(value) == "string" and hex(value) or value
end

local function restore()
	for part, original in snap.parts do
		part.Color, part.Material = original[1], original[2]
	end
	for labelObject, color in snap.labels do
		labelObject.TextColor3 = color
	end
	for p, v in snap.lighting do
		Lighting[p] = v
	end
	for e, values in snap.effects do
		for p, v in values do
			e[p] = v
		end
	end
	local grading = Lighting:FindFirstChild(GRADING_NAME)
	if grading then
		grading:Destroy()
	end
end

local function stretchOf(part)
	local node = part.Parent
	while node and node ~= map do
		local stretch = node:GetAttribute("Trecho")
		if stretch then
			return stretch, node:GetAttribute("IsBossRoom")
		end
		node = node.Parent
	end
	return nil, false
end

local function zoneOf(instance)
	local node = instance.Parent
	while node and node ~= map do
		if node.Parent and node.Parent.Name == "Zones" then
			return node.Name
		end
		node = node.Parent
	end
	return nil
end

-- Lighting, atmosphere, bloom, sun rays and grading of a theme; parts untouched.
local function applyLighting(theme)
	for p, v in theme.lighting do
		Lighting[p] = convert(v)
	end
	for e in snap.effects do
		local values = (e:IsA("Atmosphere") and theme.atmosphere)
			or (e:IsA("BloomEffect") and theme.bloom)
			or (e:IsA("SunRaysEffect") and theme.sunRays)
			or nil
		for p, v in values or {} do
			e[p] = convert(v)
		end
	end
	local grading = Lighting:FindFirstChild(GRADING_NAME)
	if not grading then
		grading = Instance.new("ColorCorrectionEffect")
		grading.Name = GRADING_NAME
		grading.Parent = Lighting
	end
	for p, v in theme.grading do
		grading[p] = convert(v)
	end
end

local function apply(themeName)
	local theme = assert(THEMES[themeName], "unknown palette " .. tostring(themeName))
	restore()
	for part, original in snap.parts do
		local k = key(original[1])
		local color, token
		local stretch, boss = stretchOf(part)
		local zoneColors = theme.zoneParts and theme.zoneParts[part.Name]
		if zoneColors and zoneColors[zoneOf(part) or ""] then
			color = zoneColors[zoneOf(part)]
		elseif theme.byName and theme.byName[part.Name] then
			color = theme.byName[part.Name]
		elseif stretch then
			local t = TRECHO[stretch]
			local role = (k == t.floor and "floor") or (k == t.wall and "wall") or (k == t.accent and "accent") or nil
			if role then
				color = theme.stages[stretch][role]
			end
		end
		if not color then
			token = GENERIC[k]
			if token and string.sub(part.Name, 1, 4) == "Ramp" then
				token = token == "trainingAccent" and "trainingRamp" or "brainrotRamp"
			elseif token and string.sub(token, 1, 6) == "facade" and BY_NAME[part.Name] then
				token = BY_NAME[part.Name]
			end
			color = token and theme.colors[token]
		end
		if color then
			part.Color = hex(color)
		end
		local material = original[2]
		if material ~= M.Glass and material ~= M.Neon then
			local role = MATERIAL_ROLE[part.Name]
			if role == "stageFloor" and boss then
				role = "bossFloor"
			end
			material = (role and theme.materials[role]) or theme.materials.default
		end
		if token and theme.neon[token] and NEON_PARTS[part.Name] then
			material = M.Neon
		end
		part.Material = material
	end
	for labelObject, original in snap.labels do
		local token = GENERIC[key(original)]
		local color = token and theme.colors[token]
		local holder = labelObject.Parent and labelObject.Parent.Parent
		if theme.signText and holder and holder.Name == "SignBoard" then
			color = theme.signText[zoneOf(holder) or ""] or color
		end
		if color then
			labelObject.TextColor3 = hex(color)
		end
	end
	applyLighting(theme)
	return theme.name
end

-- Changes only the lighting, keeping the colours of the current palette.
local function light(themeName)
	applyLighting(assert(THEMES[themeName], "unknown keyframe " .. tostring(themeName)))
	return THEMES[themeName].name
end

_G.BrainrotPalettes = { apply = apply, light = light, restore = restore, themes = THEMES }
return "palettes loaded: A, B, C, H1, H2, H3, I1, I2, I3; lighting keyframes: A, B, C, Morning"

--!nocheck
--[[
	Brainrot Evolution - map blockout generator (stage E1).
	tools/mapbuild/blockout.luau

	Runs inside Roblox Studio (Command Bar or MCP execute_luau) on the map
	working copy only. Rebuilds Workspace.Map from scratch and removes the
	template Baseplate and SpawnLocation. Creates no scripts.

	Every module is a Model with:
	  Root       invisible PrimaryPart at the module origin
	  Collision  invisible parts that define where players walk and collide
	  Visual     non-colliding look; replaceable without touching the rest
	  Anchors    invisible markers for future systems (prompts, zones, spawns)

	Coordinates use (L, F): L = to the right of the spawn's facing direction,
	F = forward. World position = Vector3.new(L, y, -F). Units are studs.
	All tunable numbers are in P.
]]

local CollectionService = game:GetService("CollectionService")

local WORKING_COPY = "map/brainrot-world.rbxl"
assert(workspace:GetAttribute("BrainrotMapWorkingCopy") == WORKING_COPY, "blockout: not the map working copy")
assert(game.PlaceId == 0, "blockout: refusing to run in a published place")

local VERSION = "E3-I1"
local WORLD_ID = "World1"

local P = {
	zoneAngle = 50, -- degrees between forward and each side zone
	zoneDistance = 90, -- spawn to terrace front edge
	terraceHalfWidth = 60,
	level2Start = 21,
	level3Start = 47,
	terraceEnd = 78,
	reserveEnd = 106, -- expansion reserve behind the terrace
	rowDepths = { 8, 34, 60 },
	rowHeights = { 0, 6, 12 },
	trainingRows = { { -36, -12, 12, 36 }, { -36, -12, 12, 36 }, { -36, -12, 12, 36 } },
	brainrotRows = { { -36, -18, 0, 18, 36 }, { -30, -12, 6, 24, 42 }, { -36, -18, 0, 18, 36 } },
	expansionDepth = 92,
	expansionHeight = 18,
	portalF = 140,
	-- World 1 has 35 Stages (decided 2026-12-08). Boss rooms are the bigger
	-- ones; only the last one ends the route (no exit). Keep bossStages equal
	-- to Balance.stages.bosses: the server warns at start if they differ.
	stageCount = 35,
	bossStages = { [10] = true, [20] = true, [30] = true, [35] = true },
	room = {
		half = 36, -- 72 x 72 interior
		bossHalf = 52, -- 104 x 104 interior
		wall = 2,
		height = 22,
		door = 24,
		connector = 16,
		vestibule = 24,
		vestibuleHalf = 16,
	},
	-- Zone signs: toward the portal side, out of the mirante's view of the
	-- terrace, low enough to keep the landmarks visible above them.
	zoneSign = { distance = 71, angle = 29.5 },
	mirante = 50,
	shop = { L = -62, F = -32 },
	eggs = { L = 62, F = -32 },
	leaderboards = { L = 0, F = -74 },
	feedback = { L = -64, F = -74 },
	-- Phase 7: the Pet Fuser totem, mirroring the Feedback niche, on the
	-- eggs' side of the plaza.
	fuser = { L = 64, F = -74 },
	-- Approved L3: 1.5x model; facades near it lowered so its base shows.
	blender = { L = -100, F = 192, scale = 1.5, facadeRadius = 45, facadeHeight = 10 },
	-- Brainrots landmark (replaced the vanity mirror): same facade rule as L3.
	phone = { L = 100, F = 192, tilt = 25, lean = 8, facadeRadius = 45, facadeHeight = 10 },
	-- Return pads by the exit: free one alone on the right, the two paid ones
	-- side by side on the left (seen facing the exit). Same size and frame.
	returnPads = { size = 8, routeGap = 5, fromExit = 6, pairGap = 2 },
	-- Festival lamps (spawn ring and terrace corners); poles get thin colliders.
	lamps = {
		spawn = { { 18, 46 }, { -18, 46 }, { 83.5, 34 }, { -83.5, 34 }, { 148.5, 34 }, { -148.5, 34 } },
		spawnHeight = 12,
		spawnRange = 34,
		terraceHeight = 18,
		terraceRange = 48,
	},
}
local R = P.room

local function hex(s)
	return Color3.fromHex(s)
end

local C = {
	floor = hex("2B1E5C"),
	path = hex("FFF1D6"),
	cyan = hex("00C2FF"),
	violet = hex("7B2FFF"),
	pink = hex("FF2E93"),
	lime = hex("7ED321"),
	orange = hex("FF6A00"),
	red = hex("E8232F"),
	gold = hex("FFC400"),
	goldLight = hex("FFE27A"),
	teal = hex("0E6F73"),
	plum = hex("4E2463"),
	coral = hex("A8392F"),
	dark = hex("1B1433"),
	locked = hex("3A3552"),
	neutral = hex("9A97B5"),
	white = hex("F4F1FF"),
	hedge = hex("124E52"),
	trainingLow = hex("2A4FC9"),
	trainingHigh = hex("4A22A8"),
	brainrotLow = hex("A01E63"),
	brainrotHigh = hex("6E1450"),
}
local CYL = Enum.PartType.Cylinder
local BALL = Enum.PartType.Ball
local FRONT, BACK, TOP = Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Top

-- Geometry helpers -----------------------------------------------------------

local function W(L, F, y)
	return Vector3.new(L, y or 0, -F)
end

-- CFrame at (L, F, y) whose front (-Z) faces the point (tL, tF).
local function facing(L, F, y, tL, tF)
	return CFrame.lookAt(W(L, F, y), W(tL, tF, y))
end

-- Turns the X axis (a cylinder's axis) upright.
local function upright(cf)
	return cf * CFrame.Angles(0, 0, math.rad(90))
end

-- Turns the X axis along Z.
local function alongZ(cf)
	return cf * CFrame.Angles(0, math.rad(90), 0)
end

local function zoneAxes(side)
	local a = math.rad(P.zoneAngle)
	return side * math.sin(a), math.cos(a), math.cos(a), -side * math.sin(a)
end

-- (L, F) of a point given by depth into the zone and tangent t
-- (t > 0 is to the visitor's right when facing the zone).
local function zonePoint(side, depth, t)
	local rL, rF, tL, tF = zoneAxes(side)
	local d = P.zoneDistance + depth
	return rL * d + tL * t, rF * d + tF * t
end

-- Zone frame: origin at the terrace front centre, -Z into the zone, +X = tangent.
local function zoneFrame(side)
	local rL, rF, tL, tF = zoneAxes(side)
	return CFrame.fromMatrix(W(rL * P.zoneDistance, rF * P.zoneDistance, 0), Vector3.new(tL, 0, -tF), Vector3.yAxis)
end

local function zoneLocal(zcf, t, y, depth)
	return zcf * CFrame.new(t, y, -depth)
end

-- Instance helpers -------------------------------------------------------------

local function newPart(class, props)
	local p = Instance.new(class)
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	if props.Shape then
		p.Shape = props.Shape
	end
	for key, value in props do
		if key ~= "Shape" then
			p[key] = value
		end
	end
	return p
end

local function folder(parent, name)
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function makeModule(parent, name, cf, attributes, tags)
	local model = Instance.new("Model")
	model.Name = name
	local root = newPart("Part", {
		Name = "Root",
		Size = Vector3.one,
		CFrame = cf,
		Transparency = 1,
		CanCollide = false,
		CanTouch = false,
		CanQuery = false,
	})
	root.Parent = model
	model.PrimaryPart = root
	local m = { model = model, cf = cf }
	for _, folderName in { "Collision", "Visual", "Anchors" } do
		m[folderName] = folder(model, folderName)
	end
	model:SetAttribute("WorldId", WORLD_ID)
	model:SetAttribute("BuildVersion", VERSION)
	for key, value in attributes or {} do
		model:SetAttribute(key, value)
	end
	CollectionService:AddTag(model, "MapModule")
	for _, tag in tags or {} do
		CollectionService:AddTag(model, tag)
	end
	model.Parent = parent
	return m
end

local function split(extra)
	local class, props = "Part", {}
	for key, value in extra or {} do
		if key == "Class" then
			class = value
		else
			props[key] = value
		end
	end
	return class, props
end

-- target: a module table (uses its Visual folder) or any Instance.
local function visual(target, name, cf, size, color, extra)
	local class, props = split(extra)
	props.Name, props.CFrame, props.Size, props.Color = name, cf, size, color
	props.CanCollide, props.CanTouch, props.CanQuery = false, false, false
	local p = newPart(class, props)
	p.Parent = typeof(target) == "Instance" and target or target.Visual
	return p
end

local function collider(m, name, cf, size, extra)
	local class, props = split(extra)
	props.Name, props.CFrame, props.Size = name, cf, size
	props.Transparency, props.CanCollide, props.CanTouch, props.CanQuery = 1, true, false, true
	local p = newPart(class, props)
	p.Parent = m.Collision
	return p
end

local function solid(m, name, cf, size, color, extra)
	collider(m, name, cf, size, extra)
	return visual(m, name, cf, size, color, extra)
end

local function anchor(m, name, cf, size)
	local p = newPart("Part", {
		Name = name,
		CFrame = cf,
		Size = size or Vector3.one,
		Transparency = 1,
		CanCollide = false,
		CanTouch = false,
		CanQuery = false,
	})
	p.Parent = m.Anchors
	return p
end

local function label(part, face, text, color)
	-- On a Top face the text's "up" follows the part's X axis. Turning the
	-- (square) part makes it read upright for someone walking toward -Z.
	if face == TOP then
		part.CFrame *= CFrame.Angles(0, -math.pi / 2, 0)
	end
	-- TextScaled stops at 100 px per line, so tall faces need fewer pixels per stud.
	local height = (face == TOP or face == Enum.NormalId.Bottom) and part.Size.Z or part.Size.Y
	local _, breaks = string.gsub(text, "\n", "")
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Label"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = math.clamp(math.floor(100 * (breaks + 1) / height), 8, 40)
	gui.LightInfluence = 0
	gui.MaxDistance = 500
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.GothamBlack
	t.TextScaled = true
	t.TextColor3 = color or C.white
	t.TextStrokeTransparency = 0.5
	t.Text = text
	t.Parent = gui
	gui.Parent = part
	return gui
end

-- Clean up -------------------------------------------------------------------

local previous = workspace:FindFirstChild("Map")
if previous then
	previous:Destroy()
end
for _, name in { "Baseplate", "SpawnLocation" } do
	local template = workspace:FindFirstChild(name)
	if template and template:IsA("BasePart") then
		template:Destroy()
	end
end

local map = Instance.new("Folder")
map.Name = "Map"
map:SetAttribute("BuildVersion", VERSION)
map:SetAttribute("Generator", "tools/mapbuild/blockout.luau")
map:SetAttribute("WorldId", WORLD_ID)

local plaza = folder(map, "Plaza")
local landmarks = folder(plaza, "Landmarks")
folder(plaza, "Lighting")
local zones = folder(map, "Zones")
local collection = folder(map, "Collection")
local services = folder(map, "Services")
local stages = folder(map, "Stages")

-- Ground -------------------------------------------------------------------------

do
	local ground = makeModule(plaza, "Ground", CFrame.new(), { ModuleType = "Ground" })
	local function slab(name, L0, L1, F0, F1)
		solid(ground, name, CFrame.new(W((L0 + L1) / 2, (F0 + F1) / 2, -1)), Vector3.new(L1 - L0, 2, F1 - F0), C.floor)
	end
	-- The centre stops at the portal so the stage floors never overlap it.
	slab("Centre", -40, 40, -100, P.portalF + 6)
	slab("West", -205, -40, -100, 210)
	slab("East", 40, 205, -100, 210)
end

-- Paths --------------------------------------------------------------------------

do
	local paths = makeModule(plaza, "Paths", CFrame.new(), { ModuleType = "Paths" })
	local function strip(name, aL, aF, bL, bF, width)
		local a, b = W(aL, aF, 0.1), W(bL, bF, 0.1)
		visual(paths, name, CFrame.lookAt((a + b) / 2, b), Vector3.new(width, 0.2, (b - a).Magnitude), C.path)
	end
	strip("Main", 0, 20, 0, P.portalF - 6, 22)
	for _, side in { -1, 1 } do
		local rL, rF = zoneAxes(side)
		strip(side < 0 and "ToTraining" or "ToBrainrots", rL * 20, rF * 20, rL * P.zoneDistance, rF * P.zoneDistance, 14)
	end
	for name, target in { ToShop = P.shop, ToEggs = P.eggs } do
		local len = math.sqrt(target.L ^ 2 + target.F ^ 2)
		local uL, uF = target.L / len, target.F / len
		strip(name, uL * 20, uF * 20, uL * (len - 12), uF * (len - 12), 10)
	end
	strip("ToLeaderboards", 0, -20, 0, P.leaderboards.F + 6, 10)
end

-- Spawn --------------------------------------------------------------------------

do
	local spawnModule = makeModule(plaza, "Spawn", CFrame.new(), { ModuleType = "Spawn" })
	local base = upright(CFrame.new(0, 0.2, 0))
	collider(spawnModule, "Medallion", base, Vector3.new(0.4, 40, 40), { Shape = CYL })
	visual(spawnModule, "MedallionRim", base, Vector3.new(0.4, 40, 40), C.path, { Shape = CYL })
	visual(spawnModule, "MedallionBand", upright(CFrame.new(0, 0.21, 0)), Vector3.new(0.42, 30, 30), C.pink, { Shape = CYL })
	visual(spawnModule, "MedallionCore", upright(CFrame.new(0, 0.22, 0)), Vector3.new(0.44, 16, 16), C.violet, { Shape = CYL })
	-- Several spawn points spread the arrivals; all face forward.
	for i = 0, 5 do
		local a = math.rad(i * 60 + 30)
		local point = newPart("SpawnLocation", {
			Name = "SpawnPoint_" .. (i + 1),
			CFrame = CFrame.new(9 * math.cos(a), 0.5, 9 * math.sin(a)),
			Size = Vector3.new(5, 0.2, 5),
			Transparency = 1,
			CanCollide = false,
			CanTouch = false,
			CanQuery = false,
		})
		point.Parent = spawnModule.Anchors
	end
end

-- Perimeter: facades plus an invisible boundary --------------------------------

do
	local perimeter = makeModule(plaza, "Perimeter", CFrame.new(), { ModuleType = "Perimeter" })
	local p3L, p3F = zonePoint(-1, 0, -(P.terraceHalfWidth + 1))
	local p4L, p4F = zonePoint(-1, P.reserveEnd, -(P.terraceHalfWidth + 1))
	local p5L, p5F = zonePoint(-1, P.reserveEnd, P.terraceHalfWidth + 1)
	local leftSide = { { -122, -90 }, { -150, -52 }, { p3L, p3F }, { p4L, p4F }, { p5L, p5F }, { -40, P.portalF + 6 } }
	local points = {}
	for _, p in leftSide do
		table.insert(points, p)
	end
	for i = #leftSide, 1, -1 do
		table.insert(points, { -leftSide[i][1], leftSide[i][2] })
	end

	local rng = Random.new(20261201)
	local palette = { C.teal, C.plum, C.coral }
	local colorIndex = 0
	local function facade(cL, cF, uL, uF, length)
		colorIndex += 1
		local h = rng:NextInteger(18, 30)
		-- Facades behind the two side landmarks are lowered so their bases show.
		for _, lm in { P.blender, P.phone } do
			if Vector2.new(cL - lm.L, cF - lm.F).Magnitude < lm.facadeRadius then
				h = lm.facadeHeight
			end
		end
		local cf = CFrame.lookAt(W(cL, cF, h / 2), W(cL + uL, cF + uF, h / 2))
			* CFrame.Angles(0, 0, math.rad(rng:NextNumber(-3, 3)))
		visual(perimeter, "Facade", cf, Vector3.new(8, h, length + 0.6), palette[colorIndex % #palette + 1])
	end

	local count = #points
	for i = 1, count do
		local a, b = points[i], points[i % count + 1]
		local isPortal = a[1] == -40 and b[1] == 40
		if not isPortal then
			local dL, dF = b[1] - a[1], b[2] - a[2]
			local len = math.sqrt(dL * dL + dF * dF)
			local uL, uF = dL / len, dF / len
			local nL, nF = -uF, uL -- outward: the polygon runs clockwise
			local mL, mF = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
			collider(
				perimeter,
				"Boundary",
				CFrame.lookAt(W(mL + nL, mF + nF, 30), W(mL + nL + uL, mF + nF + uF, 30)),
				Vector3.new(2, 60, len + 2)
			)
			local isGate = a[1] == 150 and b[1] == 122 -- back-right chamfer
			local function along(s)
				return a[1] + uL * s + nL * 4, a[2] + uF * s + nF * 4
			end
			if isGate then
				local gateWidth = 26
				local side = (len - gateWidth) / 2
				local fL, fF = along(side / 2)
				facade(fL, fF, uL, uF, side)
				fL, fF = along(len - side / 2)
				facade(fL, fF, uL, uF, side)
				local gL, gF = along(len / 2)
				local gcf = CFrame.lookAt(W(gL, gF, 0), W(gL + uL, gF + uF, 0))
				local gate = makeModule(
					plaza,
					"ExpansionGate_01",
					gcf,
					{ ModuleType = "ExpansionGate", ExpansionSlot = true },
					{ "ExpansionSlot" }
				)
				for _, s in { -1, 1 } do
					visual(gate, "Post", gcf * CFrame.new(0, 12, s * 11.5), Vector3.new(9, 24, 3), C.violet)
				end
				visual(gate, "Lintel", gcf * CFrame.new(0, 22, 0), Vector3.new(9, 4, 26), C.violet)
				visual(gate, "Panel", gcf * CFrame.new(2, 10, 0), Vector3.new(2, 20, 20), C.plum)
				anchor(gate, "Opening", gcf * CFrame.new(0, 10, 0), Vector3.new(8, 20, 20))
			else
				local segments = math.max(1, math.floor(len / 22 + 0.5))
				local segLen = len / segments
				for j = 1, segments do
					local fL, fF = along(segLen * (j - 0.5))
					facade(fL, fF, uL, uF, segLen)
				end
			end
		end
	end
end

-- Landmarks ------------------------------------------------------------------

do -- Stage portal: speaker-stack pillars and a giant TV frame.
	local cf = CFrame.new(W(0, P.portalF, 0))
	local portal = makeModule(landmarks, "StagePortal", cf, { ModuleType = "Landmark", Landmark = "StagePortal" })
	local rng = Random.new(140)
	for _, s in { -1, 1 } do
		collider(portal, "Pillar", cf * CFrame.new(s * 34, 24, 0), Vector3.new(12, 48, 12))
		for i = 0, 2 do
			local box = cf
				* CFrame.new(s * 34 + rng:NextNumber(-0.8, 0.8), 8 + 16 * i, rng:NextNumber(-0.8, 0.8))
				* CFrame.Angles(0, math.rad(rng:NextNumber(-4, 4)), 0)
			visual(portal, "Speaker", box, Vector3.new(12, 16, 12), i % 2 == 0 and C.orange or C.red)
			visual(portal, "Cone", alongZ(box * CFrame.new(0, -1, 6.3)), Vector3.new(0.8, 9, 9), C.dark, { Shape = CYL })
			visual(portal, "Tweeter", alongZ(box * CFrame.new(0, 5.5, 6.4)), Vector3.new(0.8, 3, 3), C.dark, { Shape = CYL })
		end
		-- Closes the gap between the pillar and the vestibule.
		solid(portal, "BackWall", cf * CFrame.new(s * 22, R.height / 2, -7), Vector3.new(12, R.height, 2), C.dark)
	end
	visual(portal, "TvFrame", cf * CFrame.new(0, 47, 0), Vector3.new(96, 14, 14), C.red)
	local screen = visual(portal, "TvScreen", cf * CFrame.new(0, 47, 7.1), Vector3.new(84, 9, 0.6), C.dark)
	label(screen, BACK, "STAGES", C.orange)
	for _, s in { -1, 1 } do
		visual(portal, "Antenna", cf * CFrame.new(s * 10, 58, 0) * CFrame.Angles(0, 0, math.rad(s * -28)), Vector3.new(0.8, 14, 0.8), C.dark)
	end
	visual(portal, "Swag", cf * CFrame.new(0, 38, 4), Vector3.new(56, 4, 1), C.red)
	for _, s in { -1, 1 } do
		visual(portal, "Drape", cf * CFrame.new(s * 26.5, 31, 4), Vector3.new(3, 14, 1), C.red)
	end
end

do -- Blender (Training landmark), approved L3. Behind the facade: visual only.
	local k = P.blender.scale
	local cf = facing(P.blender.L, P.blender.F, 0, 0, 0) * CFrame.Angles(math.rad(-4), 0, math.rad(3))
	local blender = makeModule(landmarks, "Blender", cf, { ModuleType = "Landmark", Landmark = "Blender", Zone = "Training" })
	-- Unscaled offsets and sizes; everything is multiplied by k.
	local function piece(name, x, y, z, size, color, extra, turn)
		local pcf = cf * CFrame.new(x * k, y * k, z * k)
		if turn then
			pcf = turn(pcf)
		end
		return visual(blender, name, pcf, size * k, color, extra)
	end
	local glass = { Shape = CYL, Material = Enum.Material.Glass, Transparency = 0.45 }
	piece("Foot", 0, 1, 0, Vector3.new(20, 2, 20), C.trainingHigh)
	piece("Base", 0, 7, 0, Vector3.new(18, 10, 18), C.trainingLow)
	piece("Panel", 0, 7, -9.2, Vector3.new(13, 6, 0.6), C.dark)
	for i, color in { C.cyan, C.white, C.pink } do
		piece("Button", -4 + (i - 1) * 4, 6, -9.7, Vector3.new(0.8, 2.2, 2.2), color, { Shape = CYL }, alongZ)
	end
	piece("Dial", 0, 9.4, -9.7, Vector3.new(0.8, 2.6, 2.6), C.white, { Shape = CYL }, alongZ)
	piece("Collar", 0, 13, 0, Vector3.new(2, 16, 16), C.dark, { Shape = CYL }, upright)
	piece("JarBottom", 0, 17.5, 0, Vector3.new(7, 13, 13), C.cyan, glass, upright)
	piece("Jar", 0, 31, 0, Vector3.new(20, 17, 17), C.cyan, glass, upright)
	piece("Energy", 0, 24, 0, Vector3.new(16, 11, 11), C.cyan, { Shape = CYL, Material = Enum.Material.Neon, Transparency = 0.1 }, upright)
	piece("Splash", 0, 33, 0, Vector3.new(7, 7, 7), C.white, { Shape = BALL, Material = Enum.Material.Neon, Transparency = 0.15 })
	for _, a in { 20, 110 } do
		piece("Blade", 0, 15.5, 0, Vector3.new(9, 0.5, 1.4), C.neutral, nil, function(p)
			return p * CFrame.Angles(0, math.rad(a), math.rad(8))
		end)
	end
	for i = 0, 2 do
		piece("Mark", -3, 26 + i * 4.5, -8.4, Vector3.new(4, 0.5, 0.3), C.white)
	end
	piece("Handle", 12.5, 31, 0, Vector3.new(3, 16, 3.5), C.dark)
	piece("HandleTop", 10, 38, 0, Vector3.new(4, 2.5, 3.5), C.dark)
	piece("HandleBottom", 10, 24, 0, Vector3.new(4, 2.5, 3.5), C.dark)
	piece("Spout", -6, 40.2, -6, Vector3.new(6, 2.4, 5), C.cyan, { Class = "WedgePart", Material = Enum.Material.Glass, Transparency = 0.45 }, function(p)
		return p * CFrame.Angles(0, math.rad(225), 0)
	end)
	piece("Lid", 0, 41, 0, Vector3.new(2.5, 18, 18), C.dark, { Shape = CYL }, upright)
	piece("Knob", 0, 43.5, 0, Vector3.new(2.5, 7, 7), C.cyan, { Shape = CYL }, upright)
end

do -- Smartphone (Brainrots landmark). Behind the facade: visual only.
	-- Screen shows static, like an old TV without signal: present but quiet.
	local base = facing(P.phone.L, P.phone.F, 0, 0, 0)
	local phone = makeModule(landmarks, "Smartphone", base, { ModuleType = "Landmark", Landmark = "Smartphone", Zone = "Brainrots" })
	visual(phone, "Plinth", base * CFrame.new(0, 2.5, 0), Vector3.new(34, 5, 16), C.neutral)
	visual(phone, "PlinthBand", base * CFrame.new(0, 4.6, 0), Vector3.new(34.4, 0.8, 16.4), C.pink)
	local w, h, d, r = 30, 56, 3.4, 4
	-- Leans back a little and turns clockwise (seen from the front) about the
	-- bottom centre; the low corner sinks into the plinth.
	local corner = (w / 2) * math.sin(math.rad(P.phone.tilt))
	local body = base * CFrame.new(0, 5 + corner - 3, 0)
		* CFrame.Angles(math.rad(P.phone.lean), 0, 0)
		* CFrame.Angles(0, 0, math.rad(P.phone.tilt))
		* CFrame.new(0, h / 2, 0)
	local case = C.brainrotLow
	visual(phone, "Case", body, Vector3.new(w - 2 * r, h, d), case)
	visual(phone, "Case", body, Vector3.new(w, h - 2 * r, d), case)
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			visual(phone, "CaseCorner", alongZ(body * CFrame.new(sx * (w / 2 - r), sy * (h / 2 - r), 0)), Vector3.new(d, 2 * r, 2 * r), case, { Shape = CYL })
		end
	end
	visual(phone, "Bezel", body * CFrame.new(0, 0, -d / 2 - 0.05), Vector3.new(w - 2, h - 2, 0.2), C.dark)
	local screen = visual(phone, "Screen", body * CFrame.new(0, -0.5, -d / 2 - 0.2), Vector3.new(w - 4, h - 6, 0.2), hex("5A5A60"))
	visual(phone, "Notch", body * CFrame.new(0, h / 2 - 2, -d / 2 - 0.25), Vector3.new(6, 1.2, 0.2), C.dark)
	visual(phone, "SideButton", body * CFrame.new(w / 2 + 0.3, 10, 0), Vector3.new(0.6, 6, 1.6), C.dark)
	visual(phone, "SideButton", body * CFrame.new(w / 2 + 0.3, 3, 0), Vector3.new(0.6, 4, 1.6), C.dark)
	visual(phone, "Lens", alongZ(body * CFrame.new(-w / 2 + 6, h / 2 - 6, d / 2 + 0.3)), Vector3.new(0.6, 5, 5), C.dark, { Shape = CYL })
	-- Static: a fixed grid of grey cells, lit like any surface (no glow at night),
	-- with faint scanlines and one darker rolling band.
	local gui = Instance.new("SurfaceGui")
	gui.Face = FRONT
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 10
	gui.LightInfluence = 1
	gui.MaxDistance = 400
	local cols, rows = 13, 25
	local noise = Random.new(25)
	for x = 0, cols - 1 do
		for y = 0, rows - 1 do
			local g = noise:NextNumber(0.4, 0.6)
			local cell = Instance.new("Frame")
			cell.BorderSizePixel = 0
			cell.BackgroundColor3 = Color3.new(g, g, g * 1.02)
			cell.Position = UDim2.fromScale(x / cols, y / rows)
			cell.Size = UDim2.fromScale(1 / cols + 0.002, 1 / rows + 0.002)
			cell.Parent = gui
		end
	end
	for y = 0, 49 do
		local line = Instance.new("Frame")
		line.BorderSizePixel, line.BackgroundColor3, line.BackgroundTransparency = 0, Color3.new(0, 0, 0), 0.82
		line.Position, line.Size = UDim2.fromScale(0, y / 50), UDim2.fromScale(1, 0.006)
		line.Parent = gui
	end
	local band = Instance.new("Frame")
	band.BorderSizePixel, band.BackgroundColor3, band.BackgroundTransparency = 0, Color3.new(0, 0, 0), 0.6
	band.Position, band.Size = UDim2.fromScale(0, 0.62), UDim2.fromScale(1, 0.07)
	band.Parent = gui
	gui.Parent = screen
end

-- Zones ------------------------------------------------------------------------

local function buildTerrace(zoneFolder, zcf, colors)
	local terrace = makeModule(zoneFolder, "Terrace", zcf, { ModuleType = "Terrace" })
	local hw = P.terraceHalfWidth
	local function box(name, d0, d1, y0, y1, color)
		solid(terrace, name, zoneLocal(zcf, 0, (y0 + y1) / 2, (d0 + d1) / 2), Vector3.new(2 * hw, y1 - y0, d1 - d0), color)
	end
	visual(terrace, "Level1Floor", zoneLocal(zcf, 0, 0.1, P.level2Start / 2), Vector3.new(2 * hw, 0.2, P.level2Start), colors.floor)
	box("Level2", P.level2Start, P.terraceEnd, 0, 6, colors.low)
	box("Level3", P.level3Start, P.terraceEnd, 6, 12, colors.high)
	for _, s in { -1, 1 } do
		local t = s * (hw - 5)
		-- WedgePart rises toward its +Z; turned around so it rises into the zone.
		for i, ramp in { { start = P.level2Start - 12, y = 0 }, { start = P.level3Start - 12, y = 6 } } do
			solid(
				terrace,
				"Ramp" .. i,
				zoneLocal(zcf, t, ramp.y + 3, ramp.start + 6) * CFrame.Angles(0, math.pi, 0),
				Vector3.new(10, 6, 12),
				colors.ramp,
				{ Class = "WedgePart" }
			)
		end
	end
end

local function buildReserve(zoneFolder, zcf, slots)
	local reserve = makeModule(zoneFolder, "ExpansionReserve", zcf, {
		ModuleType = "ExpansionReserve",
		ExpansionSlot = true,
		FutureRowCapacity = #slots,
	}, { "ExpansionSlot" })
	local depth = P.reserveEnd - P.terraceEnd
	solid(reserve, "Hedge", zoneLocal(zcf, 0, 8, P.terraceEnd + depth / 2), Vector3.new(2 * P.terraceHalfWidth, 16, depth), C.hedge)
	for i, t in slots do
		anchor(reserve, string.format("FutureSlot_%02d", i), zoneLocal(zcf, t, P.expansionHeight, P.expansionDepth), Vector3.new(2, 2, 2))
	end
end

local function buildWayfinding(zoneFolder, side, title, color)
	local a = math.rad(P.zoneSign.angle)
	local L, F = side * P.zoneSign.distance * math.sin(a), P.zoneSign.distance * math.cos(a)
	local cf = facing(L, F, 0, 0, 0)
	local way = makeModule(zoneFolder, "Wayfinding", cf, { ModuleType = "Wayfinding" })
	-- The board (10..15) stays below the line of sight to the landmarks.
	solid(way, "SignPost", cf * CFrame.new(0, 5, 0), Vector3.new(1.6, 10, 1.6), C.dark)
	local board = visual(way, "SignBoard", cf * CFrame.new(0, 12.5, 0), Vector3.new(16, 5, 1), color)
	label(board, FRONT, title, C.white)
	local rL, rF = zoneAxes(side)
	visual(way, "Mirante", upright(CFrame.new(W(rL * P.mirante, rF * P.mirante, 0.13))), Vector3.new(0.26, 14, 14), color, { Shape = CYL })
	anchor(way, "Mirante", CFrame.new(W(rL * P.mirante, rF * P.mirante, 3)))
end

local function buildTrainingPad(padsFolder, cf, index, row)
	local id = string.format("TrainingPad_%02d", index)
	local unlocked = index <= 2 -- static preview of the two states
	local pad = makeModule(padsFolder, id, cf, {
		ModuleType = "TrainingPad",
		PadId = id,
		Index = index,
		Row = row,
		PreviewState = unlocked and "Unlocked" or "Locked",
		Placeholder = true,
	}, { "TrainingPad" })
	pad.model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	collider(pad, "Pad", cf * CFrame.new(0, 0.3, 0), Vector3.new(16, 0.6, 16))
	visual(pad, "Border", cf * CFrame.new(0, 0.3, 0), Vector3.new(16, 0.6, 16), C.violet)
	local surface = visual(pad, "Surface", cf * CFrame.new(0, 0.31, 0), Vector3.new(13, 0.62, 13), unlocked and C.cyan or C.locked)
	label(surface, TOP, string.format("%02d", index), unlocked and C.dark or C.neutral)
	local plaque = visual(pad, "Plaque", cf * CFrame.new(0, 1.7, -8.3), Vector3.new(8, 3.4, 0.6), C.dark)
	label(plaque, BACK, unlocked and string.format("PAD %02d\nUNLOCKED", index) or string.format("PAD %02d\nREBIRTHS ?", index), unlocked and C.cyan or C.neutral)
	anchor(pad, "PadZone", cf * CFrame.new(0, 5, 0), Vector3.new(16, 10, 16))
	anchor(pad, "BubbleArea", cf * CFrame.new(0, 6, 0), Vector3.new(22, 12, 22))
end

local function buildBrainrotPodium(padsFolder, cf, index, row, isLast)
	local id = string.format("BrainrotPodium_%02d", index)
	local state = index == 1 and "Equipped" or (index <= 4 and "Available" or "Locked")
	local ring = state == "Equipped" and C.lime or (state == "Available" and C.pink or C.locked)
	local pad = makeModule(padsFolder, id, cf, {
		ModuleType = "BrainrotPodium",
		PadId = id,
		Index = index,
		Row = row,
		PreviewState = state,
		Placeholder = true,
	}, { "BrainrotPodium" })
	pad.model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local disc = upright(cf * CFrame.new(0, 0.3, 0))
	collider(pad, "Pad", disc, Vector3.new(0.6, 10, 10), { Shape = CYL })
	visual(pad, "Ring", disc, Vector3.new(0.6, 10, 10), ring, { Shape = CYL })
	visual(pad, "Disc", upright(cf * CFrame.new(0, 0.31, 0)), Vector3.new(0.62, 7.5, 7.5), state == "Locked" and C.dark or C.white, { Shape = CYL })
	-- Soft glow: a thin neon rim around the pad and a short-range light, so the
	-- pads stand out at night without glare on the neighbours.
	local halo = visual(pad, "Halo", upright(cf * CFrame.new(0, 0.12, 0)), Vector3.new(0.24, 11.2, 11.2), C.pink, {
		Shape = CYL,
		Material = Enum.Material.Neon,
		Transparency = state == "Locked" and 0.55 or 0.2,
	})
	local glow = Instance.new("PointLight")
	glow.Range, glow.Brightness, glow.Shadows = 10, state == "Locked" and 0.6 or 1.1, false
	glow.Color = hex("FFC2DC")
	glow.Parent = halo
	local pedestal = solid(pad, "Pedestal", cf * CFrame.new(0, 1, -7), Vector3.new(6, 2, 4), C.plum)
	label(pedestal, BACK, string.format("B%02d %s", index, string.upper(state)), state == "Locked" and C.neutral or C.white)
	-- Neutral stand-in for a Brainrot (planning volume up to 8 x 6 x 6).
	local body = state == "Locked" and C.locked or C.neutral
	collider(pad, "Figure", cf * CFrame.new(0, 6, -7), Vector3.new(4, 8, 3))
	visual(pad, "FigureBody", cf * CFrame.new(0, 4.5, -7), Vector3.new(4, 5, 2.5), body)
	visual(pad, "FigureHead", cf * CFrame.new(0, 8.5, -7), Vector3.new(3, 3, 3), body, { Shape = BALL })
	if isLast then
		visual(pad, "FinalBackdrop", cf * CFrame.new(0, 7, -10), Vector3.new(14, 14, 1), C.pink)
	end
	anchor(pad, "Prompt", cf * CFrame.new(0, 3, 0))
	anchor(pad, "Display", cf * CFrame.new(0, 2, -7))
	anchor(pad, "PadZone", cf * CFrame.new(0, 4, 0), Vector3.new(10, 8, 10))
end

local function buildZone(side, name, title, colors, rows, padBuilder)
	local zcf = zoneFrame(side)
	local zoneFolder = folder(zones, name)
	zoneFolder:SetAttribute("Side", side < 0 and "Left" or "Right")
	buildTerrace(zoneFolder, zcf, colors)
	local padsFolder = folder(zoneFolder, "Pads")
	local total = 0
	for _, row in rows do
		total += #row
	end
	local index = 0
	for row, tangents in rows do
		for _, t in tangents do
			index += 1
			padBuilder(padsFolder, zoneLocal(zcf, t, P.rowHeights[row], P.rowDepths[row]), index, row, index == total)
		end
	end
	buildReserve(zoneFolder, zcf, rows[3])
	buildWayfinding(zoneFolder, side, title, colors.sign)
end

buildZone(-1, "Training", "TRAINING", {
	floor = hex("1E3C8F"),
	low = C.trainingLow,
	high = C.trainingHigh,
	ramp = C.cyan,
	sign = C.cyan,
}, P.trainingRows, buildTrainingPad)

buildZone(1, "Brainrots", "BRAINROTS", {
	floor = hex("6A1446"),
	low = C.brainrotLow,
	high = C.brainrotHigh,
	ramp = C.pink,
	sign = C.pink,
}, P.brainrotRows, buildBrainrotPodium)

-- Festival lamps --------------------------------------------------------------------

do
	local lamps = makeModule(plaza, "FestivalLamps", CFrame.new(), { ModuleType = "Lighting", Cosmetic = true })
	local bulb, warm = hex("FFB85C"), hex("FFCC8A")
	local function lampPost(name, L, F, height, range)
		local base = CFrame.new(W(L, F, 0))
		local post = folder(lamps.Visual, name)
		collider(lamps, name .. "_Pole", base * CFrame.new(0, height / 2, 0), Vector3.new(1, height, 1))
		visual(post, "LampFoot", base * CFrame.new(0, 0.6, 0), Vector3.new(2.4, 1.2, 2.4), C.dark)
		visual(post, "LampPole", base * CFrame.new(0, height / 2, 0), Vector3.new(0.7, height, 0.7), C.dark)
		visual(post, "LampArm", base * CFrame.new(0, height, 0), Vector3.new(3.2, 0.5, 0.5), C.dark)
		for _, s in { -1, 1 } do
			local globe = visual(post, "LampGlobe", base * CFrame.new(s * 1.6, height - 1.1, 0), Vector3.new(1.8, 1.8, 1.8), bulb, {
				Shape = BALL,
				Material = Enum.Material.Neon,
			})
			if s == 1 then
				local l = Instance.new("PointLight")
				l.Range, l.Brightness, l.Color, l.Shadows = range, 1.4, warm, false
				l.Parent = globe
			end
		end
	end
	-- Ring around the spawn, between the path spokes; the front pair stays out
	-- of the spawn's line of sight to the zone signs.
	for i, spot in P.lamps.spawn do
		local a = math.rad(spot[1])
		lampPost(string.format("SpawnLamp_%02d", i), spot[2] * math.sin(a), spot[2] * math.cos(a), P.lamps.spawnHeight, P.lamps.spawnRange)
	end
	-- Outer front corners of the two terraces.
	local n = 0
	for _, side in { -1, 1 } do
		for _, t in { -(P.terraceHalfWidth + 6), P.terraceHalfWidth + 6 } do
			n += 1
			local L, F = zonePoint(side, -4, t)
			lampPost(string.format("TerraceLamp_%02d", n), L, F, P.lamps.terraceHeight, P.lamps.terraceRange)
		end
	end
end

-- Collection: eggs ---------------------------------------------------------------

do
	local eggsFolder = folder(collection, "Eggs")
	local cf = facing(P.eggs.L, P.eggs.F, 0, 0, 0)
	local carton = makeModule(eggsFolder, "EggCarton", cf, { ModuleType = "EggCarton", Placeholder = true })
	local body = solid(carton, "Carton", cf * CFrame.new(0, 1.5, 0), Vector3.new(30, 3, 12), C.lime)
	label(body, FRONT, "EGGS", C.dark)
	visual(carton, "Lid", cf * CFrame.lookAt(Vector3.new(0, 7.2, 7.5), Vector3.new(0, 7.2 + 0.94, 7.5 + 0.34)), Vector3.new(30, 0.8, 9), C.pink)
	-- Numbered left to right as seen by a visitor facing the carton.
	for i, x in { 9, 0, -9 } do
		local scf = cf * CFrame.new(x, 3, 0)
		local stand = makeModule(eggsFolder, string.format("EggStand_%02d", i), scf, {
			ModuleType = "EggStand",
			Index = i,
			Placeholder = true,
		}, { "EggStand" })
		visual(stand, "Cup", upright(scf * CFrame.new(0, 0.6, 0)), Vector3.new(1.2, 7, 7), C.pink, { Shape = CYL })
		local egg = visual(stand, "Egg", scf * CFrame.new(0, 4.45, 0), Vector3.new(5, 5, 5), C.white, { Shape = BALL })
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Scale = Vector3.new(1, 1.3, 1)
		mesh.Parent = egg
		collider(stand, "Egg", scf * CFrame.new(0, 3.5, 0), Vector3.new(5, 7, 5))
		anchor(stand, "Prompt", cf * CFrame.new(x, 3, -9))
	end
end

-- Services -----------------------------------------------------------------------

do -- Shop: a giant vending machine turned into a stall.
	local cf = facing(P.shop.L, P.shop.F, 0, 0, 0)
	local shop = makeModule(services, "Shop", cf, { ModuleType = "Shop", Placeholder = true }, { "Shop" })
	local tilt = CFrame.Angles(0, 0, math.rad(3))
	collider(shop, "Machine", cf * CFrame.new(0, 8, 0), Vector3.new(12, 16, 8))
	visual(shop, "Body", cf * CFrame.new(0, 8, 0) * tilt, Vector3.new(12, 16, 8), C.violet)
	visual(shop, "Window", cf * CFrame.new(-1, 8.5, -4.05) * tilt, Vector3.new(8, 10, 0.2), C.path)
	local sign = visual(shop, "Sign", cf * CFrame.new(0, 14.6, -4.2) * tilt, Vector3.new(11, 2.4, 0.3), C.pink)
	label(sign, FRONT, "SHOP", C.white)
	solid(shop, "Counter", cf * CFrame.new(0, 1.75, -6.5), Vector3.new(14, 3.5, 3), C.pink)
	anchor(shop, "Prompt", cf * CFrame.new(0, 3, -9.5))
end

do -- Leaderboards: a wall of stacked old TVs.
	local cf = facing(P.leaderboards.L, P.leaderboards.F, 0, 0, 0)
	local boards = makeModule(services, "Leaderboards", cf, { ModuleType = "Leaderboards", Placeholder = true })
	solid(boards, "Cabinet", cf * CFrame.new(0, 2, 0), Vector3.new(52, 4, 8), C.plum)
	local rng = Random.new(74)
	-- Numbered left to right as seen by a visitor facing the wall.
	for i, x in { 17, 0, -17 } do
		local pcf = cf * CFrame.new(x, 4, 0) * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-2.5, 2.5)))
		local panel = makeModule(services, string.format("LeaderboardPanel_%02d", i), pcf, {
			ModuleType = "LeaderboardPanel",
			Index = i,
			Placeholder = true,
		}, { "Leaderboard" })
		panel.model.Parent = boards.model
		solid(panel, "Tv", pcf * CFrame.new(0, 5.5, 0), Vector3.new(15, 11, 7), i % 2 == 0 and C.coral or C.dark)
		local screen = visual(panel, "Screen", pcf * CFrame.new(0, 5.5, -3.6), Vector3.new(12.5, 8.5, 0.3), C.floor)
		label(screen, FRONT, "RANKING " .. i, C.white)
		anchor(panel, "Screen", pcf * CFrame.new(0, 5.5, -3.8), Vector3.new(12.5, 8.5, 0.2))
	end
end

do -- Feedback: a giant megaphone in a small niche.
	local cf = facing(P.feedback.L, P.feedback.F, 0, 0, 0)
	local fb = makeModule(services, "Feedback", cf, { ModuleType = "FeedbackTotem", Placeholder = true }, { "FeedbackTotem" })
	solid(fb, "NicheBack", cf * CFrame.new(0, 5, 5), Vector3.new(16, 10, 2), C.coral)
	for _, s in { -1, 1 } do
		solid(fb, "NicheSide", cf * CFrame.new(s * 8, 5, 0), Vector3.new(2, 10, 10), C.coral)
	end
	solid(fb, "Stand", upright(cf * CFrame.new(0, 3, 1)), Vector3.new(6, 1.4, 1.4), C.dark, { Shape = CYL })
	visual(fb, "Bell", alongZ(cf * CFrame.new(0, 7, -1)), Vector3.new(6, 5, 5), C.pink, { Shape = CYL })
	visual(fb, "Mouth", alongZ(cf * CFrame.new(0, 7, -4.5)), Vector3.new(1, 8, 8), C.white, { Shape = CYL })
	local sign = visual(fb, "Sign", cf * CFrame.new(0, 10.9, 4), Vector3.new(16, 2.5, 0.3), C.dark)
	label(sign, FRONT, "FEEDBACK", C.white)
	anchor(fb, "Prompt", cf * CFrame.new(0, 3, -7))
end

do -- Pet Fuser (Phase 7): a totem where 5 equal pets become a Requiem.
	local cf = facing(P.fuser.L, P.fuser.F, 0, 0, 0)
	local fz = makeModule(services, "PetFuser", cf, { ModuleType = "PetFuser", Placeholder = true }, { "PetFuser" })
	solid(fz, "Base", upright(cf * CFrame.new(0, 0.75, 0)), Vector3.new(1.5, 12, 12), C.dark, { Shape = CYL })
	solid(fz, "Column", upright(cf * CFrame.new(0, 5, 0)), Vector3.new(7, 3.5, 3.5), C.violet, { Shape = CYL })
	visual(fz, "Ring", upright(cf * CFrame.new(0, 8.6, 0)), Vector3.new(0.8, 7, 7), C.pink, { Shape = CYL })
	visual(fz, "Core", cf * CFrame.new(0, 11, 0), Vector3.new(5, 5, 5), C.cyan, { Shape = BALL, Material = Enum.Material.Neon })
	local sign = visual(fz, "Sign", cf * CFrame.new(0, 2.2, -6.2), Vector3.new(10, 2, 0.3), C.dark)
	label(sign, FRONT, "PET FUSER", C.white)
	anchor(fz, "Prompt", cf * CFrame.new(0, 3, -8))
end

-- Stages -----------------------------------------------------------------------

local TRECHOS = {
	{ id = "StreetFestival", floor = hex("3B1F14"), wall = C.orange, accent = C.red, text = C.orange },
	{ id = "Backstage", floor = hex("1E2A3A"), wall = C.teal, accent = C.violet, text = C.cyan },
	{ id = "BossRehearsal", floor = hex("24101C"), wall = hex("6B1035"), accent = C.red, text = C.red },
	{ id = "MainStage", floor = hex("1A0A24"), wall = hex("4A0F2A"), accent = C.red, text = C.red },
}

local function isBoss(k)
	return P.bossStages[k] == true
end

-- Position of a room within its block of ten (1..10): the themes and props
-- repeat every ten rooms (decided 2026-12-10; new themes in the polish).
local function inBlock(k)
	return (k - 1) % 10 + 1
end

local function trechoFor(k)
	if isBoss(k) then
		return TRECHOS[4]
	end
	return TRECHOS[math.min(3, math.ceil(inBlock(k) / 3))]
end

-- Horde planning positions for a 72 x 72 room, (lateral, forward from centre).
local ENEMY_LAYOUT = {
	{ -16, -4 }, { -6, -6 }, { 6, -6 }, { 16, -4 },
	{ -14, 10 }, { -4, 14 }, { 4, 14 }, { 14, 10 },
}

local function buildStage(k, centerF)
	local boss = isBoss(k)
	local last = k == P.stageCount
	local H = boss and R.bossHalf or R.half
	local tr = trechoFor(k)
	local cf = CFrame.new(W(0, centerF, 0))
	local function at(l, y, f)
		return cf * CFrame.new(l, y, -f)
	end
	local id = string.format("Stage_%02d", k)
	local m = makeModule(stages, id, cf, {
		ModuleType = "StageRoom",
		StageIndex = k,
		Trecho = tr.id,
		IsBossRoom = boss,
		EndOfRoute = last,
		InteriorSize = 2 * H,
	}, { "StageRoom" })
	m.model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local outer = H + R.wall
	local entryHalf = k == 1 and R.vestibuleHalf or R.door / 2
	local entryLen = k == 1 and R.vestibule or R.connector
	local entryMid = -outer - entryLen / 2

	solid(m, "Floor", at(0, -1, 0), Vector3.new(2 * outer, 2, 2 * outer), tr.floor)
	solid(m, "EntryFloor", at(0, -1, entryMid), Vector3.new(2 * (entryHalf + R.wall), 2, entryLen), tr.floor)
	for _, s in { -1, 1 } do
		solid(m, "EntryWall", at(s * (entryHalf + R.wall / 2), R.height / 2, entryMid), Vector3.new(R.wall, R.height, entryLen), tr.wall)
	end

	local function doorWall(name, f, hasDoor)
		if hasDoor then
			local seg = outer - R.door / 2
			for _, s in { -1, 1 } do
				solid(m, name, at(s * (R.door / 2 + seg / 2), R.height / 2, f), Vector3.new(seg, R.height, R.wall), tr.wall)
				visual(m, name .. "Frame", at(s * (R.door / 2 + 1), (R.height + 2) / 2, f), Vector3.new(2, R.height + 2, R.wall + 1), tr.accent)
			end
		else
			solid(m, name, at(0, R.height / 2, f), Vector3.new(2 * outer, R.height, R.wall), tr.wall)
		end
	end
	doorWall("BackWall", -(H + R.wall / 2), true)
	doorWall("FrontWall", H + R.wall / 2, not last)
	for _, s in { -1, 1 } do
		solid(m, "SideWall", at(s * (H + R.wall / 2), R.height / 2, 0), Vector3.new(R.wall, R.height, 2 * outer), tr.wall)
	end

	-- Number shown to players arriving through the entry.
	local sign = visual(m, "StageSign", at(0, R.height - 2, -outer - 0.4), Vector3.new(R.door - 2, 4, 0.6), C.dark)
	label(sign, BACK, "STAGE " .. k, tr.text)

	-- Return pads: one column beside the exit, same size and frame; the colour
	-- of the top tells the category (free yellow, paid magenta).
	local padsFolder = folder(m.model, "ReturnPads")
	local function returnPad(name, l, y, f, size, multiplier, paid)
		local pcf = at(l, y, f)
		local rp = makeModule(padsFolder, name, pcf, {
			ModuleType = "ReturnPad",
			StageIndex = k,
			Multiplier = multiplier,
			Paid = paid,
			Placeholder = paid,
		}, { "ReturnPad" })
		collider(rp, "Pad", pcf * CFrame.new(0, 0.3, 0), Vector3.new(size, 0.6, size))
		-- Same neutral frame for every pad (a thin 0.25 stud edge), so only the
		-- top colour differs. A thin dark ring (the identity's "meme outline")
		-- separates the face from the frame and from the ochre walls.
		visual(rp, "Base", pcf * CFrame.new(0, 0.3, 0), Vector3.new(size, 0.6, size), C.neutral)
		visual(rp, "Ring", pcf * CFrame.new(0, 0.31, 0), Vector3.new(size - 0.5, 0.62, size - 0.5), C.dark)
		-- Free yellow; paid 2x magenta and 10x cyan (P3). Plain plastic keeps the
		-- gold (Neon turned it lemon); a weak, short light above the pad keeps it
		-- from going mustard in a wall's shadow without tinting the walls.
		local topColor = not paid and C.gold or (multiplier == 2 and C.pink or C.cyan)
		-- Turned a quarter like the saved map (square, so it looks the same).
		local top = visual(rp, "Top", pcf * CFrame.new(0, 0.32, 0) * CFrame.Angles(0, -math.pi / 2, 0), Vector3.new(size - 1, 0.64, size - 1), topColor)
		-- The text floats above the pad as a 2D label instead of lying on it: a flat
		-- label is seen at a low angle from afar (about 11 degrees from the spawn
		-- side of the room), which squashes the letters to a few pixels. A
		-- billboard always faces the camera, so it stays readable from ~40 studs.
		-- Its size is in studs (8 x 2.2, the width of the pad), it is hidden by
		-- walls (not AlwaysOnTop) and ignores the light, so it reads at any hour.
		-- It floats 8.5 studs above the pad, clear of it and of a standard avatar
		-- standing on it, so it stands out.
		-- White text with a solid dark outline (the identity's "meme outline")
		-- separates it from the ring and the walls; a soft glow in the colour of
		-- the pad (three stacked, fading halos) makes it eye-catching.
		local billboard = Instance.new("BillboardGui")
		billboard.Name = "PadBillboard"
		billboard.Adornee = top
		billboard.Size = UDim2.new(size, 0, 2.2, 0)
		billboard.ExtentsOffsetWorldSpace = Vector3.new(0, 8.5, 0)
		billboard.AlwaysOnTop = false
		billboard.LightInfluence = 0
		billboard.MaxDistance = 120
		local content = paid and (multiplier .. "x") or "RETURN"
		local text = Instance.new("TextLabel")
		text.Name = "Text"
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.Font = Enum.Font.GothamBlack
		text.TextScaled = true
		text.TextColor3 = Color3.new(1, 1, 1)
		text.TextStrokeTransparency = 1
		text.Text = content
		text.ZIndex = 2
		local outline = Instance.new("UIStroke")
		outline.Name = "Outline"
		outline.Color = C.dark
		outline.Thickness = 4
		outline.LineJoinMode = Enum.LineJoinMode.Round
		outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		outline.Parent = text
		text.Parent = billboard
		for i, halo in { { 26, 0.9 }, { 18, 0.8 }, { 10, 0.62 } } do
			local glow = Instance.new("TextLabel")
			glow.Name = "Glow" .. i
			glow.Size = UDim2.fromScale(1, 1)
			glow.BackgroundTransparency = 1
			glow.Font = Enum.Font.GothamBlack
			glow.TextScaled = true
			glow.Text = content
			glow.TextTransparency = 1 -- only its stroke shows
			glow.ZIndex = 1
			local stroke = Instance.new("UIStroke")
			stroke.Name = "Halo"
			stroke.Color = topColor
			stroke.Thickness, stroke.Transparency = halo[1], halo[2]
			stroke.LineJoinMode = Enum.LineJoinMode.Round
			stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
			stroke.Parent = glow
			glow.Parent = billboard
		end
		billboard.Parent = top
		local glowAttachment = Instance.new("Attachment")
		glowAttachment.Name = "PadGlowAttachment"
		glowAttachment.Position = Vector3.new(0, 2, 0)
		glowAttachment.Parent = top
		local glow = Instance.new("PointLight")
		glow.Name = "PadLight"
		glow.Color, glow.Brightness, glow.Range, glow.Shadows = Color3.fromRGB(255, 238, 196), 1.5, 5, false
		glow.Parent = glowAttachment
		anchor(rp, "PadZone", pcf * CFrame.new(0, 4, 0), Vector3.new(size, 8, size))
		return rp
	end
	-- No extra signage (beacon, flee sign, floor arrows): it blocked the view
	-- of the stage number signs.
	local RP = P.returnPads
	local nearL = R.door / 2 + RP.routeGap + RP.size / 2
	local f = H - RP.fromExit
	returnPad("ReturnPad_Free", nearL, 0, f, RP.size, 1, false)
	returnPad("ReturnPad_2x", -nearL, 0, f, RP.size, 2, true)
	returnPad("ReturnPad_10x", -(nearL + RP.size + RP.pairGap), 0, f, RP.size, 10, true)


	-- Anchors for future systems.
	anchor(m, "Arrival", at(0, 3, -(H - 4)))
	anchor(m, "RoomVolume", at(0, 12, 0), Vector3.new(2 * H, 24, 2 * H))
	if not last then
		anchor(m, "ExitGate", at(0, R.height / 2, H + R.wall / 2), Vector3.new(R.door, R.height, R.wall))
	end
	local markers = folder(m.model, "BlockoutMarkers")
	markers:SetAttribute("BlockoutOnly", true)
	local scale = H / R.half
	for i, p in ENEMY_LAYOUT do
		local ecf = at(p[1] * scale, 0, p[2] * scale)
		anchor(m, "EnemySpawn_" .. i, ecf * CFrame.new(0, 3, 0))
		-- Above the boss stage circle (y 0..0.1) to avoid z-fighting.
		visual(markers, "EnemyMarker_" .. i, upright(ecf * CFrame.new(0, 0.15, 0)), Vector3.new(0.1, 3, 3), C.red, { Shape = CYL })
	end
	if boss then
		anchor(m, "BossSpawn", at(0, 3, 24))
	end

	-- Edge decoration per stretch (never in the centre or the route).
	-- The StreetFestival stalls and the Backstage scaffolds were removed
	-- (they took useful floor space).
	if tr.id == "BossRehearsal" then
		local h = 8 + 3 * (inBlock(k) - 7)
		for _, s in { -1, 1 } do
			for _, f in { -14, 4 } do
				visual(m, "Banner", at(s * (H - 0.3), R.height - h / 2, f), Vector3.new(0.4, h, 7), tr.accent)
			end
		end
	end
	-- At most one oversized prop per stretch of three rooms.
	if inBlock(k) == 2 then
		local p = at(-26, 0, -24)
		solid(m, "GiantCup", upright(p * CFrame.new(0, 8, 0)), Vector3.new(16, 10, 10), C.white, { Shape = CYL })
		visual(m, "GiantCupStripe", upright(p * CFrame.new(0, 10, 0)), Vector3.new(3, 10.2, 10.2), C.red, { Shape = CYL })
		visual(m, "GiantCupLid", upright(p * CFrame.new(0, 16.5, 0)), Vector3.new(1, 11, 11), C.red, { Shape = CYL })
		visual(m, "GiantCupStraw", p * CFrame.new(1.5, 20, 0) * CFrame.Angles(0, 0, math.rad(-15)), Vector3.new(0.8, 10, 0.8), C.orange)
	elseif inBlock(k) == 5 then
		local p = at(26, 0, -24)
		solid(m, "GiantSpotlightBase", upright(p * CFrame.new(0, 1, 0)), Vector3.new(2, 7, 7), C.dark, { Shape = CYL })
		visual(m, "GiantSpotlightPole", p * CFrame.new(0, 7, 0), Vector3.new(1.4, 10, 1.4), C.dark)
		visual(m, "GiantSpotlightLamp", p * CFrame.new(0, 13, 0) * CFrame.Angles(0, math.rad(-130), math.rad(35)), Vector3.new(9, 7, 7), C.dark, { Shape = CYL })
	elseif inBlock(k) == 8 then
		local p = at(-26, 0, -24)
		solid(m, "GiantDrum", upright(p * CFrame.new(0, 3, 0)), Vector3.new(6, 12, 12), C.red, { Shape = CYL })
		visual(m, "GiantDrumSkin", upright(p * CFrame.new(0, 6.1, 0)), Vector3.new(0.4, 12, 12), C.white, { Shape = CYL })
	end

	-- The curtains, the boss figure and the beacon belong to the end of the
	-- route; the other boss rooms keep their exit clear.
	if boss and last then
		for i = 0, 5 do
			visual(m, "Curtain", at(-25 + i * 10, 10, H - 0.4 - (i % 2) * 0.5), Vector3.new(10.2, 20, 0.6), C.red)
		end
		visual(m, "CurtainValance", at(0, 21, H - 1.2), Vector3.new(64, 3, 1), hex("7A0F1E"))
		visual(m, "StageCircle", upright(at(0, 0.05, 6)), Vector3.new(0.1, 44, 44), hex("3A1030"), { Shape = CYL })
		local holder = Instance.new("Model")
		holder.Name = "BossPlaceholder"
		holder:SetAttribute("Placeholder", true)
		holder.Parent = m.Visual
		visual(holder, "Body", at(0, 12, 32), Vector3.new(16, 24, 10), hex("3A2E4A"))
		visual(holder, "Head", at(0, 30, 32), Vector3.new(12, 12, 12), hex("3A2E4A"), { Shape = BALL })

		-- Tall marker that can be seen down the route; kept streamed in.
		local beacon = makeModule(stages, "BossBeacon_01", at(0, 0, outer + 6), { ModuleType = "BossBeacon", StageIndex = k })
		beacon.model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		for _, s in { -1, 1 } do
			visual(beacon, "Tower", at(s * 30, 35, outer + 6), Vector3.new(6, 70, 6), C.red)
		end
		visual(beacon, "Bar", at(0, 68.5, outer + 6), Vector3.new(66, 3, 3), C.red, { Material = Enum.Material.Neon })
	end
end

do
	local frontOuter = P.portalF + 6 -- back face of the portal
	local centers = {}
	for k = 1, P.stageCount do
		local H = isBoss(k) and R.bossHalf or R.half
		local entry = k == 1 and R.vestibule or R.connector
		centers[k] = frontOuter + entry + R.wall + H
		frontOuter = centers[k] + H + R.wall
		buildStage(k, centers[k])
	end
	map:SetAttribute("RouteEndF", frontOuter)
end

-- Identity I1 "Piazza in festa" (approved) -----------------------------------------
-- The map is built with the E1 working colours above; this pass maps each of
-- them to its I1 role, exactly as in the approved study (palettes.luau).

do
	local M = Enum.Material
	local ROLE = {
		["2B1E5C"] = "ground", ["FFF1D6"] = "path", ["00C2FF"] = "trainingAccent", ["7B2FFF"] = "violet",
		["FF2E93"] = "pink", ["7ED321"] = "lime", ["FF6A00"] = "orange", ["E8232F"] = "red",
		["FFC400"] = "gold", ["FFE27A"] = "goldLight", ["0E6F73"] = "facadeA", ["4E2463"] = "facadeB",
		["A8392F"] = "facadeC", ["1B1433"] = "dark", ["3A3552"] = "locked", ["9A97B5"] = "neutral",
		["F4F1FF"] = "white", ["124E52"] = "hedge", ["2A4FC9"] = "trainingLow", ["4A22A8"] = "trainingHigh",
		["A01E63"] = "brainrotLow", ["6E1450"] = "brainrotHigh", ["1E3C8F"] = "trainingFloor",
		["6A1446"] = "brainrotFloor", ["3A2E4A"] = "bossFigure", ["7A0F1E"] = "valance", ["3A1030"] = "stageCircle",
	}
	local FACADE_REUSE = {
		Pedestal = "pedestal", PaidNiche = "niche", Cabinet = "cabinet", Tv = "tv",
		NicheBack = "feedbackNiche", NicheSide = "feedbackNiche", Panel = "expansionPanel",
	}
	local COLORS = {
		ground = "C9B08C", path = "F4EEE3", trainingAccent = "16A9E0", violet = "34497A", pink = "E5338C",
		lime = "8DBF3F", orange = "EE8A32", red = "E0472E", gold = "FFC21C", goldLight = "FFE08A",
		facadeA = "A3B38E", facadeB = "C9724C", facadeC = "E2B45E", dark = "2A2430", locked = "8F877C",
		neutral = "E9E1D3", white = "FFFDF7", hedge = "557F45",
		trainingLow = "4C93D6", trainingHigh = "3A78BC", trainingFloor = "74B3E6", trainingRamp = "A6D2F2",
		brainrotLow = "D65B92", brainrotHigh = "B8467A", brainrotFloor = "E683AE", brainrotRamp = "F2ADCB",
		bossFigure = "4A3F55", valance = "8E2A2A", stageCircle = "6B3A2E",
		pedestal = "F1EADC", niche = "F1EADC", cabinet = "A3B38E", tv = "2A2430", feedbackNiche = "C9724C", expansionPanel = "C9724C",
	}
	-- Stage stretches: E1 floor/wall/accent -> I1.
	local STRETCH = {
		StreetFestival = { from = { "3B1F14", "FF6A00", "E8232F" }, to = { "9C7A5B", "E2B45E", "E0472E" } },
		Backstage = { from = { "1E2A3A", "0E6F73", "7B2FFF" }, to = { "5C5852", "7C8E9C", "FFC21C" } },
		BossRehearsal = { from = { "24101C", "6B1035", "E8232F" }, to = { "4E3030", "9A3434", "FFC21C" } },
		MainStage = { from = { "1A0A24", "4A0F2A", "E8232F" }, to = { "7A5236", "5E1F2A", "FFC21C" } },
	}
	-- Exceptions by part name; sign boards are ink with the zone colour in the text.
	local BY_NAME = {
		MedallionRim = "F4EEE3", MedallionBand = "2A2430", MedallionCore = "FFC21C",
		Speaker = "2A2430", Cone = "5E5866", Tweeter = "5E5866", SignBoard = "2A2430",
	}
	local SIGN_TEXT = { Training = "4FB6F0", Brainrots = "F05A9E" }
	local MATERIAL = {
		Centre = M.Cobblestone, West = M.Cobblestone, East = M.Cobblestone, Facade = M.Plaster,
		Floor = M.Cobblestone, EntryFloor = M.Cobblestone, SideWall = M.Plaster, BackWall = M.Plaster,
		FrontWall = M.Plaster, EntryWall = M.Plaster, Hedge = M.Grass, Curtain = M.Fabric,
		CurtainValance = M.Fabric, Swag = M.Fabric, Drape = M.Fabric, StallAwning = M.Fabric,
		Speaker = M.Plastic, Carton = M.Cardboard,
	}
	local function keyOf(c)
		return string.upper(c:ToHex())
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
	for _, part in map:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local k = keyOf(part.Color)
			local color
			local stretch, boss = stretchOf(part)
			if BY_NAME[part.Name] then
				color = BY_NAME[part.Name]
			elseif stretch then
				local t = STRETCH[stretch]
				for i, from in t.from do
					if k == from then
						color = t.to[i]
					end
				end
			end
			if not color then
				local role = ROLE[k]
				if role and string.sub(part.Name, 1, 4) == "Ramp" then
					role = role == "trainingAccent" and "trainingRamp" or "brainrotRamp"
				elseif role and string.sub(role, 1, 6) == "facade" and FACADE_REUSE[part.Name] then
					role = FACADE_REUSE[part.Name]
				end
				color = role and COLORS[role]
			end
			if color then
				part.Color = hex(color)
			end
			if part.Material ~= M.Glass and part.Material ~= M.Neon then
				local material = MATERIAL[part.Name] or M.SmoothPlastic
				if boss and part.Name == "Floor" then
					material = M.WoodPlanks
				end
				part.Material = material
			end
		elseif part:IsA("TextLabel") then
			local holder = part.Parent and part.Parent.Parent
			local role = ROLE[keyOf(part.TextColor3)]
			local color = role and COLORS[role]
			if holder and holder.Name == "SignBoard" then
				color = SIGN_TEXT[zoneOf(holder) or ""] or color
			end
			if color then
				part.TextColor3 = hex(color)
			end
		end
	end
	map:SetAttribute("Identity", "I1 Piazza in festa")
end

-- Daytime lighting of the identity (the client day/night cycle starts from it).
do
	local Lighting = game:GetService("Lighting")
	local function set(object, props)
		for k, v in props do
			object[k] = type(v) == "string" and hex(v) or v
		end
	end
	set(Lighting, {
		ClockTime = 13.5, Brightness = 2.7, Ambient = "77736E", OutdoorAmbient = "97928A",
		ColorShift_Top = "FFF0DA", ExposureCompensation = -0.15, EnvironmentDiffuseScale = 1, EnvironmentSpecularScale = 0.5,
	})
	local function effect(class, name)
		local e = Lighting:FindFirstChildOfClass(class)
		if name then
			e = Lighting:FindFirstChild(name)
		end
		if not e then
			e = Instance.new(class)
			e.Name = name or class
			e.Parent = Lighting
		end
		return e
	end
	set(effect("Atmosphere"), { Density = 0.2, Offset = 0, Color = "DCE6EF", Decay = "A9BCD0", Glare = 0.05, Haze = 0.5 })
	set(effect("BloomEffect"), { Intensity = 0.3, Size = 18, Threshold = 2.2 })
	set(effect("SunRaysEffect"), { Intensity = 0.04, Spread = 0.5 })
	set(effect("ColorCorrectionEffect", "IdentityGrading"), { Saturation = 0.06, Contrast = 0.06, Brightness = 0, TintColor = "FFFBF4" })
end

map.Parent = workspace

local parts = 0
for _, d in map:GetDescendants() do
	if d:IsA("BasePart") then
		parts += 1
	end
end
return {
	version = VERSION,
	parts = parts,
	trainingPads = #CollectionService:GetTagged("TrainingPad"),
	brainrotPodiums = #CollectionService:GetTagged("BrainrotPodium"),
	returnPads = #CollectionService:GetTagged("ReturnPad"),
	stageRooms = #CollectionService:GetTagged("StageRoom"),
	routeEndF = map:GetAttribute("RouteEndF"),
}

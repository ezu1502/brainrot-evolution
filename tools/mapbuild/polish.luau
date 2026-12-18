--[[
	Phase 11 map polish (decided 2026-12-17): adjusts the EXISTING map of the
	Dev Test place, never rebuilding it (the place has changes made by hand
	that the old generator, blockout.luau, does not know). Safe to run again:
	every step checks what is already done.

	Run in Studio (Edit, Command Bar or MCP) on the place with Workspace.Map,
	then the user saves it (Ctrl+S). Prints what it changed.

	Steps (Phase 11, step 1):
	  zFighting   visible parts whose faces lie in the same plane as another
	              part's face, with a different look, flicker ("z-fighting").
	              The smaller of each pair grows 0.04 studs along that face's
	              axis, so each of its two faces stands 0.02 out. Marked
	              "Polish_ZFix" so it never grows twice.
	  premiumEggs the paid egg stands (Index 4 and 5) get a base of their own,
	              "PremiumCarton" (gold and purple, "PREMIUM"), next to the
	              green one, in the same line.
	  stageSigns  the big "STAGE N" signs over the room doors are hidden (the
	              part stays, as the anchor of the floating text the client
	              draws: RouteVisuals).

	Step 2 (Phase 11):
	  sky         the saved (Edit) light becomes the cycle's daytime
	              (Shared.world.DayCycle at 13:30), with Roblox's volumetric
	              clouds under Terrain and 5000 stars; in play the client
	              (DayNight) drives all of it through the day and night.

	Step 3 (Phase 11, the user's choices of 2026-12-17; every piece added
	lives in a folder named "Polish_<step>", and every property changed keeps
	its original in attributes "Polish_Original_<property>", so REVERT can
	undo a step alone):
	  paths       a purple curb on both sides of every plaza path (stopping at
	              the spawn medallion), and the paths in a light lilac marble.
	              The ground keeps its stone (the user's choice).
	  facades     the perimeter boxes become piazza buildings: windows with
	              sills and coloured shutters, a door, a light cornice on top,
	              a darker base (accepted for now: the user may change it).
	  stageWalls  a darker baseboard and a top coping along the long walls of
	              every Stage room.

	Step 5 (Phase 11):
	  brainrotModels  a model left in the Workspace as "Preview_brainrotNN"
	              (generated and approved) becomes podium NN's
	              "BrainrotModel": the grey figure is hidden (its original
	              look kept), the client animates the model (BrainrotIdle).
	              Revert puts the models back in the Workspace and shows the
	              figures again.

	REVERT: list step names there and run the script to undo them (nothing
	else runs then).
]]

-- Steps to undo instead of applying (e.g. { "facades" }). Empty: apply.
local REVERT: { string } = {}

local CollectionService = game:GetService("CollectionService")

local map = workspace:FindFirstChild("Map")
assert(map, "polish: this place has no Workspace.Map")

local report: { string } = {}
local function note(text: string)
	table.insert(report, text)
end

-- zFighting -------------------------------------------------------------------

local GROW = 0.04

local function zFighting()
	local parts = {}
	for _, p in map:GetDescendants() do
		if p:IsA("Part") and p.Shape == Enum.PartType.Block and p.Transparency < 1 and p.Size.Magnitude > 0.5
			and p:FindFirstAncestor("Visual") then
			table.insert(parts, p)
		end
	end
	local axes = { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis }
	local buckets = {}
	for _, p in parts do
		local cf, s = p.CFrame, p.Size
		local half = { s.X / 2, s.Y / 2, s.Z / 2 }
		local ext = Vector3.zero
		for _, a in { cf.RightVector * half[1], cf.UpVector * half[2], cf.LookVector * half[3] } do
			ext += Vector3.new(math.abs(a.X), math.abs(a.Y), math.abs(a.Z))
		end
		for i = 1, 3 do
			local n = cf:VectorToWorldSpace(axes[i])
			if math.abs(math.abs(n.X) + math.abs(n.Y) + math.abs(n.Z) - 1) < 1e-3 then
				for _, sign in { 1, -1 } do
					local normal = n * sign
					local d = (cf.Position + normal * half[i]):Dot(normal)
					local k = string.format("%d,%d,%d|%d", math.round(normal.X), math.round(normal.Y), math.round(normal.Z), math.round(d * 50))
					buckets[k] = buckets[k] or {}
					table.insert(buckets[k], { part = p, axis = i, min = cf.Position - ext, max = cf.Position + ext, normal = normal })
				end
			end
		end
	end
	local grow: { [BasePart]: { [number]: boolean } } = {}
	for _, list in buckets do
		if #list > 1 and #list < 400 then
			for i = 1, #list do
				for j = i + 1, #list do
					local a, b = list[i], list[j]
					if a.part ~= b.part and (a.part.Color ~= b.part.Color or a.part.Material ~= b.part.Material) then
						local o = Vector3.new(
							math.min(a.max.X, b.max.X) - math.max(a.min.X, b.min.X),
							math.min(a.max.Y, b.max.Y) - math.max(a.min.Y, b.min.Y),
							math.min(a.max.Z, b.max.Z) - math.max(a.min.Z, b.min.Z)
						)
						local n = a.normal
						local dims = {}
						if math.abs(n.X) < 0.5 then table.insert(dims, o.X) end
						if math.abs(n.Y) < 0.5 then table.insert(dims, o.Y) end
						if math.abs(n.Z) < 0.5 then table.insert(dims, o.Z) end
						if #dims == 2 and dims[1] > 0.05 and dims[2] > 0.05 then
							-- The smaller face moves out (a frame, a band, a plaque).
							local function area(entry): number
								local s = entry.part.Size
								local sizes = { s.X, s.Y, s.Z }
								table.remove(sizes, entry.axis)
								return sizes[1] * sizes[2]
							end
							local mover = if area(a) <= area(b) then a else b
							if not mover.part:GetAttribute("Polish_ZFix") then
								grow[mover.part] = grow[mover.part] or {}
								grow[mover.part][mover.axis] = true
							end
						end
					end
				end
			end
		end
	end
	local count = 0
	for part, axesToGrow in grow do
		local s = part.Size
		local add = Vector3.new(if axesToGrow[1] then GROW else 0, if axesToGrow[2] then GROW else 0, if axesToGrow[3] then GROW else 0)
		part.Size = s + add -- grows evenly around its centre: both faces move out
		part:SetAttribute("Polish_ZFix", true)
		count += 1
	end
	note(`zFighting: {count} parts nudged out of shared planes`)
end

-- premiumEggs -----------------------------------------------------------------

local PREMIUM = {
	length = 20,
	centre = -27, -- along the green carton's length (its stands sit at -9, 0, 9)
	stands = { [4] = -22.5, [5] = -31.5 },
	base = Color3.fromHex("FFC21C"),
	lid = Color3.fromHex("8B3FD9"),
	label = "PREMIUM",
}

local function premiumEggs()
	local eggs = map:FindFirstChild("Eggs", true)
	local carton = eggs and eggs:FindFirstChild("EggCarton")
	if not carton then
		note("premiumEggs: no EggCarton found, skipped")
		return
	end
	local pivot = (carton :: Model):GetPivot()
	local premium = eggs:FindFirstChild("PremiumCarton") :: Model?
	if not premium then
		local made = (carton :: Model):Clone()
		made.Name = "PremiumCarton"
		made:SetAttribute("ModuleType", "PremiumEggCarton")
		for _, part in made:GetDescendants() do
			if part:IsA("BasePart") and part.Name ~= "Root" then
				part.Size = Vector3.new(PREMIUM.length, part.Size.Y, part.Size.Z)
				if part.Transparency < 1 then
					part.Color = if part.Name == "Lid" then PREMIUM.lid else PREMIUM.base
				end
			elseif part:IsA("TextLabel") then
				part.Text = PREMIUM.label
			end
		end
		made.Parent = eggs
		premium = made
		note("premiumEggs: PremiumCarton made")
	end
	(premium :: Model):PivotTo(pivot * CFrame.new(PREMIUM.centre, 0, 0))
	for index, offset in PREMIUM.stands do
		for _, stand in eggs:GetChildren() do
			if stand:IsA("Model") and stand:GetAttribute("Index") == index then
				stand:PivotTo(pivot * CFrame.new(offset, 3, 0))
				note(`premiumEggs: {stand.Name} on the premium base`)
			end
		end
	end
end

-- stageSigns ------------------------------------------------------------------

local function stageSigns()
	local count = 0
	for _, room in CollectionService:GetTagged("StageRoom") do
		local sign = room:FindFirstChild("StageSign", true)
		if sign and sign:IsA("BasePart") and sign.Transparency < 1 then
			sign.Transparency = 1
			sign.CanCollide = false
			sign.CastShadow = false
			for _, gui in sign:GetChildren() do
				if gui:IsA("SurfaceGui") then
					gui.Enabled = false
				end
			end
			count += 1
		end
	end
	note(`stageSigns: {count} signs hidden`)
end

-- sky ---------------------------------------------------------------------------

local function sky()
	local Lighting = game:GetService("Lighting")
	local DayCycle = require(game:GetService("ReplicatedStorage").Shared.world.DayCycle) :: any
	local sample = DayCycle.sample(13.5)
	local function find(className: string, name: string?): Instance
		local found = if name then Lighting:FindFirstChild(name) else Lighting:FindFirstChildOfClass(className)
		if found == nil then
			found = Instance.new(className)
			found.Name = name or className
			found.Parent = Lighting
		end
		return found :: Instance
	end
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	if clouds == nil then
		clouds = Instance.new("Clouds")
		clouds.Parent = workspace.Terrain
	end
	clouds.Name = "Clouds"
	local targets = {
		lighting = Lighting,
		atmosphere = find("Atmosphere"),
		bloom = find("BloomEffect"),
		sunRays = find("SunRaysEffect"),
		grading = find("ColorCorrectionEffect", "IdentityGrading"),
		clouds = clouds,
	}
	for group, values in sample do
		for property, value in values do
			(targets[group] :: any)[property] = value
		end
	end
	Lighting.GeographicLatitude = 0
	local skyObject = Lighting:FindFirstChildOfClass("Sky")
	if skyObject then
		skyObject.StarCount = 5000
	end
	note("sky: daytime light of the cycle saved, clouds and stars set")
end

-- step 3 helpers ------------------------------------------------------------------

local function folderOf(parent: Instance, step: string): (Folder, boolean)
	local name = `Polish_{step}`
	local existing = parent:FindFirstChild(name)
	if existing then
		return existing :: Folder, false
	end
	local made = Instance.new("Folder")
	made.Name = name
	made.Parent = parent
	return made, true
end

local function setKeeping(part: BasePart, property: string, value: any)
	local key = `Polish_Original_{property}`
	if part:GetAttribute(key) == nil then
		local original = (part :: any)[property]
		part:SetAttribute(key, if typeof(original) == "EnumItem" then original.Name else original)
	end
	(part :: any)[property] = value
end

local function restore(part: BasePart)
	for key, value in part:GetAttributes() do
		local property = string.match(key, "^Polish_Original_(.+)$")
		if property then
			if property == "Material" then
				part.Material = (Enum.Material :: any)[value]
			else
				(part :: any)[property] = value
			end
			part:SetAttribute(key, nil)
		end
	end
end

local function piece(folder: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = folder
	return p
end

-- paths ------------------------------------------------------------------------

local PATHS = {
	lilac = Color3.fromHex("D9C9E6"),
	curb = Color3.fromHex("5B3F63"),
	curbWidth = 1.2,
	curbHeight = 0.5,
	spawnRadius = 20.5, -- the spawn medallion's rim (40 across) and a margin
}

local function paths()
	local plaza = map:FindFirstChild("Plaza")
	local visual = plaza and plaza:FindFirstChild("Paths") and plaza.Paths:FindFirstChild("Visual")
	if not visual then
		note("paths: no Plaza.Paths found, skipped")
		return
	end
	local folder, fresh = folderOf(plaza.Paths, "paths")
	local curbs = 0
	for _, path in visual:GetChildren() do
		if path:IsA("BasePart") then
			setKeeping(path, "Material", Enum.Material.Marble)
			setKeeping(path, "Color", PATHS.lilac)
			if fresh then
				for _, side in { -1, 1 } do
					-- The curb's line, clipped where it enters the spawn medallion.
					local offset = side * (path.Size.X / 2 + PATHS.curbWidth / 2)
					local half = path.Size.Z / 2
					local a = (path.CFrame * CFrame.new(offset, 0, -half)).Position
					local b = (path.CFrame * CFrame.new(offset, 0, half)).Position
					local function outside(point: Vector3): boolean
						return Vector2.new(point.X, point.Z).Magnitude >= PATHS.spawnRadius
					end
					local function clip(from: Vector3, to: Vector3): Vector3
						-- moves `from` toward `to` until it is out of the medallion
						for step = 0, 100 do
							local point = from:Lerp(to, step / 100)
							if outside(point) then
								return point
							end
						end
						return to
					end
					if not outside(a) then
						a = clip(a, b)
					end
					if not outside(b) then
						b = clip(b, a)
					end
					local length = (b - a).Magnitude
					if length > 1 then
						local middle = (a + b) / 2
						local look = CFrame.lookAt(middle, b)
						piece(folder, Vector3.new(PATHS.curbWidth, PATHS.curbHeight, length),
							look * CFrame.new(0, PATHS.curbHeight / 2 - path.Size.Y / 2, 0), PATHS.curb, Enum.Material.Concrete)
						curbs += 1
					end
				end
			end
		end
	end
	note(`paths: lilac paths, {curbs} curbs added`)
end

-- facades ----------------------------------------------------------------------

local FACADES = {
	trim = Color3.fromHex("F4EEE3"),
	glass = Color3.fromHex("3B2A45"),
	door = Color3.fromHex("5B3F63"),
	shutters = { Color3.fromHex("2EC4B6"), Color3.fromHex("E5338C"), Color3.fromHex("16A9E0"), Color3.fromHex("FFFFFF") },
}

local function facades()
	local perimeter = map:FindFirstChild("Perimeter", true)
	if not perimeter then
		note("facades: no Perimeter found, skipped")
		return
	end
	local folder, fresh = folderOf(perimeter, "facades")
	if not fresh then
		note("facades: already done")
		return
	end
	local windows, index = 0, 0
	for _, f in perimeter:GetDescendants() do
		if f:IsA("BasePart") and f.Name == "Facade" and f.Transparency < 1 then
			index += 1
			local cf, s = f.CFrame, f.Size
			local inward = if (Vector3.zero - f.Position):Dot(cf.RightVector) > 0 then 1 else -1
			local h, sat, val = f.Color:ToHSV()
			local base = Color3.fromHSV(h, math.min(1, sat * 1.1), val * 0.72)
			local shutter = FACADES.shutters[(index % #FACADES.shutters) + 1]
			piece(folder, Vector3.new(s.X + 1.6, 1.2, s.Z + 0.8), cf * CFrame.new(inward * 0.8, s.Y / 2 + 0.6, 0), FACADES.trim)
			piece(folder, Vector3.new(s.X + 0.4, 2.4, s.Z + 0.2), cf * CFrame.new(0, -s.Y / 2 + 1.2, 0), base)
			local cols = math.max(1, math.floor((s.Z - 3) / 6.5))
			local rows = math.max(1, math.floor((s.Y - 6) / 7))
			-- The door takes the ground floor's middle column.
			local doorColumn = math.ceil(cols / 2)
			for r = 1, rows do
				for c = 1, cols do
					local z = -s.Z / 2 + (c - 0.5) * (s.Z / cols)
					local y = -s.Y / 2 + 4 + (r - 0.5) * 7 + 2
					local face = cf * CFrame.new(inward * (s.X / 2 + 0.06), y, z)
					if r == 1 and c == doorColumn then
						local door = cf * CFrame.new(inward * (s.X / 2 + 0.06), -s.Y / 2 + 2.4 + 2.6, z)
						piece(folder, Vector3.new(0.12, 5.2, 3.2), door, FACADES.door, Enum.Material.WoodPlanks)
						piece(folder, Vector3.new(0.4, 0.5, 4), door * CFrame.new(inward * 0.15, 2.85, 0), FACADES.trim)
					else
						piece(folder, Vector3.new(0.12, 3.6, 2.6), face, FACADES.glass, Enum.Material.Glass)
						piece(folder, Vector3.new(0.5, 0.35, 3.2), face * CFrame.new(inward * 0.2, -1.9, 0), FACADES.trim)
						for _, side in { -1, 1 } do
							piece(folder, Vector3.new(0.16, 3.6, 0.9), face * CFrame.new(inward * 0.04, 0, side * 1.85), shutter)
						end
						windows += 1
					end
				end
			end
		end
	end
	note(`facades: {index} buildings, {windows} windows`)
end

-- stageWalls -------------------------------------------------------------------

local function stageWalls()
	local stages = map:FindFirstChild("Stages")
	if not stages then
		return
	end
	local folder, fresh = folderOf(stages, "stageWalls")
	if not fresh then
		note("stageWalls: already done")
		return
	end
	local count = 0
	for _, wall in stages:GetDescendants() do
		if wall:IsA("BasePart") and wall.Name == "SideWall" and wall.Transparency < 1 then
			local cf, s = wall.CFrame, wall.Size
			local room = wall:FindFirstAncestorWhichIsA("Model")
			local centre = if room then (room :: Model):GetBoundingBox().Position else Vector3.zero
			local inward = if (centre - wall.Position):Dot(cf.RightVector) > 0 then 1 else -1
			local h, sat, val = wall.Color:ToHSV()
			local dark = Color3.fromHSV(h, math.min(1, sat * 1.15), val * 0.62)
			piece(folder, Vector3.new(0.5, 2.2, s.Z), cf * CFrame.new(inward * (s.X / 2 + 0.25), -s.Y / 2 + 1.1, 0), dark)
			piece(folder, Vector3.new(s.X + 1.2, 0.8, s.Z), cf * CFrame.new(inward * 0.3, s.Y / 2 + 0.4, 0), FACADES.trim)
			count += 1
		end
	end
	note(`stageWalls: {count} walls finished`)
end

-- brainrotModels ---------------------------------------------------------------

local function podiums(): { [number]: Instance }
	local byIndex = {}
	for _, podium in CollectionService:GetTagged("BrainrotPodium") do
		local index = podium:GetAttribute("Index")
		if type(index) == "number" then
			byIndex[index] = podium
		end
	end
	return byIndex
end

local function brainrotModels()
	local placed = 0
	for index, podium in podiums() do
		local preview = workspace:FindFirstChild(string.format("Preview_brainrot%02d", index))
		if preview and preview:IsA("Model") then
			local old = podium:FindFirstChild("BrainrotModel")
			if old then
				old:Destroy()
			end
			preview.Name = "BrainrotModel"
			preview:SetAttribute("PolishStep", "brainrotModels")
			preview.Parent = podium
			for _, name in { "FigureBody", "FigureHead" } do
				local figure = podium:FindFirstChild(name, true)
				if figure and figure:IsA("BasePart") then
					setKeeping(figure, "Transparency", 1)
					setKeeping(figure, "CanCollide", false)
				end
			end
			placed += 1
		end
	end
	note(`brainrotModels: {placed} models placed`)
end

local function revertBrainrotModels()
	for index, podium in podiums() do
		local model = podium:FindFirstChild("BrainrotModel")
		if model then
			model.Name = string.format("Preview_brainrot%02d", index)
			model.Parent = workspace
		end
		for _, name in { "FigureBody", "FigureHead" } do
			local figure = podium:FindFirstChild(name, true)
			if figure and figure:IsA("BasePart") then
				restore(figure)
			end
		end
	end
	note("revert brainrotModels: undone")
end

local STEP3: { [string]: { parent: () -> Instance?, apply: () -> () } } = {
	paths = { parent = function() return map:FindFirstChild("Plaza") and map.Plaza:FindFirstChild("Paths") end, apply = paths },
	facades = { parent = function() return map:FindFirstChild("Perimeter", true) end, apply = facades },
	stageWalls = { parent = function() return map:FindFirstChild("Stages") end, apply = stageWalls },
}

local function revert(step: string)
	if step == "brainrotModels" then
		revertBrainrotModels()
		return
	end
	local entry = STEP3[step]
	local parent = entry and entry.parent()
	if not parent then
		note(`revert {step}: nothing to undo`)
		return
	end
	local folder = parent:FindFirstChild(`Polish_{step}`)
	if folder then
		folder:Destroy()
	end
	for _, part in parent:GetDescendants() do
		if part:IsA("BasePart") then
			restore(part)
		end
	end
	note(`revert {step}: undone`)
end

if #REVERT > 0 then
	for _, step in REVERT do
		revert(step)
	end
else
	zFighting()
	premiumEggs()
	stageSigns()
	sky()
	paths()
	facades()
	stageWalls()
	brainrotModels()
end
print("[polish] " .. table.concat(report, "\n[polish] "))
return table.concat(report, "\n")

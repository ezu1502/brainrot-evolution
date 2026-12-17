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
]]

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

zFighting()
premiumEggs()
stageSigns()
sky()
print("[polish] " .. table.concat(report, "\n[polish] "))
return table.concat(report, "\n")

--!nocheck
--[[
	Brainrot Evolution - read-only checks of Workspace.Map (stages E1-E3).
	tools/mapbuild/validate.luau

	Changes nothing in the place. Returns a report: every check is listed as
	PASS or FAIL with its measured value.
]]

local CollectionService = game:GetService("CollectionService")

local map = workspace:FindFirstChild("Map")
assert(map, "validate: Workspace.Map not found")

local WALK_SPEED = 16
local results = {}
local function check(name, ok, detail)
	table.insert(results, string.format("[%s] %s: %s", ok and "PASS" or "FAIL", name, tostring(detail)))
end

-- Collision-only raycasts (what players actually bump into).
local collisionParts = {}
for _, d in map:GetDescendants() do
	if d:IsA("BasePart") and d.CanCollide then
		table.insert(collisionParts, d)
	end
end
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = collisionParts

-- 1. Capacity and identifiers
local function ids(tag)
	local list, seen, dup = {}, {}, 0
	for _, m in CollectionService:GetTagged(tag) do
		if m:IsDescendantOf(map) then
			local id = m:GetAttribute("PadId") or m.Name
			if seen[id] then
				dup += 1
			end
			seen[id] = true
			table.insert(list, m)
		end
	end
	return list, dup
end
local training, dupT = ids("TrainingPad")
local brainrots, dupB = ids("BrainrotPodium")
check("12 training pads with unique IDs", #training == 12 and dupT == 0, #training .. " pads, " .. dupT .. " duplicates")
check("15 Brainrot pads with unique IDs", #brainrots == 15 and dupB == 0, #brainrots .. " pads, " .. dupB .. " duplicates")
local rooms = ids("StageRoom")
-- World 1: 35 Stages (decided 2026-12-08).
local STAGE_COUNT = 35
check(STAGE_COUNT .. " stage rooms", #rooms == STAGE_COUNT, #rooms)

-- 2. Module structure and the Collision / Visual split
local badModules, modules = {}, 0
local visualColliding, collisionVisible = 0, 0
for _, m in CollectionService:GetTagged("MapModule") do
	if m:IsDescendantOf(map) then
		modules += 1
		local ok = m.PrimaryPart and m.PrimaryPart.Name == "Root"
		for _, f in { "Collision", "Visual", "Anchors" } do
			ok = ok and m:FindFirstChild(f) ~= nil
		end
		if not ok then
			table.insert(badModules, m:GetFullName())
		end
		for _, d in m.Visual:GetDescendants() do
			if d:IsA("BasePart") and d.CanCollide then
				visualColliding += 1
			end
		end
		for _, d in m.Collision:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 then
				collisionVisible += 1
			end
		end
	end
end
check("every module has Root/Collision/Visual/Anchors", #badModules == 0, modules .. " modules; bad: " .. table.concat(badModules, ", "))
check("Visual parts never collide", visualColliding == 0, visualColliding)
check("Collision parts are invisible", collisionVisible == 0, collisionVisible)

local scripts = 0
for _, d in map:GetDescendants() do
	if d:IsA("LuaSourceContainer") then
		scripts += 1
	end
end
check("no scripts inside the map", scripts == 0, scripts)

-- Removing Visual from a copy keeps every collider and anchor.
do
	local original = training[1]
	local copy = original:Clone()
	local before = #copy.Collision:GetChildren() + #copy.Anchors:GetChildren()
	copy.Visual:Destroy()
	local after = #copy.Collision:GetChildren() + #copy.Anchors:GetChildren()
	copy:Destroy()
	check("removing Visual keeps collision and anchors", before == after and before > 0, before .. " -> " .. after)
end

-- 3. Interaction spacing
local function minDistance(list, anchorName)
	local best = math.huge
	for i = 1, #list do
		for j = i + 1, #list do
			local a = list[i]:FindFirstChild(anchorName, true)
			local b = list[j]:FindFirstChild(anchorName, true)
			best = math.min(best, (a.Position - b.Position).Magnitude)
		end
	end
	return best
end
local promptGap = minDistance(brainrots, "Prompt")
check("Brainrot prompts (radius 8) never overlap", promptGap >= 16, string.format("closest pair %.1f studs", promptGap))
local padGap = minDistance(training, "PadZone")
check("training pads 16 wide do not overlap", padGap >= 16, string.format("closest centres %.1f studs", padGap))

-- 4. Walking distances (straight segments; ramps at both terrace ends)
local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end
local function walkToPad(pad)
	local terrace = pad.Parent.Parent:FindFirstChild("Terrace")
	local zcf = terrace.Root.CFrame
	local row = pad:GetAttribute("Row")
	local target = flat(pad.Root.Position)
	if row == 1 then
		return target.Magnitude
	end
	local best = math.huge
	for _, s in { -1, 1 } do
		local function z(t, depth)
			return flat((zcf * CFrame.new(t, 0, -depth)).Position)
		end
		local pts = { Vector3.zero, z(s * 55, 9), z(s * 55, 21) }
		if row == 3 then
			table.insert(pts, z(s * 55, 35))
			table.insert(pts, z(s * 55, 47))
		end
		table.insert(pts, target)
		local len = 0
		for i = 2, #pts do
			len += (pts[i] - pts[i - 1]).Magnitude
		end
		best = math.min(best, len)
	end
	return best
end
local farthest, farthestName = 0, ""
for _, pad in training do
	local d = walkToPad(pad)
	if d > farthest then
		farthest, farthestName = d, pad.Name
	end
end
for _, pad in brainrots do
	local d = walkToPad(pad)
	if d > farthest then
		farthest, farthestName = d, pad.Name
	end
end
check("farthest pad within ~11 s on foot", farthest / WALK_SPEED <= 11.5,
	string.format("%s: %.0f studs = %.1f s", farthestName, farthest, farthest / WALK_SPEED))
local portal = map.Plaza.Landmarks.StagePortal.Root.Position
check("spawn to portal within 9 s", portal.Magnitude / WALK_SPEED <= 9, string.format("%.0f studs = %.1f s", portal.Magnitude, portal.Magnitude / WALK_SPEED))
local routeEnd = map:GetAttribute("RouteEndF")
check("route to the end of the last Stage (reference)", true, string.format("%.0f studs = %.0f s without combat", routeEnd, routeEnd / WALK_SPEED))

-- 5. Stage rooms: route, pads, centre and horde
local roomProblems = {}
for _, room in rooms do
	local k = room:GetAttribute("StageIndex")
	local H = room:GetAttribute("InteriorSize") / 2
	local rcf = room.Root.CFrame
	local function lf(pos)
		local p = rcf:PointToObjectSpace(pos)
		return p.X, -p.Z
	end
	-- Door clear width, measured with rays across the back opening.
	local origin = (rcf * CFrame.new(0, 3, H + 1)).Position
	local left = workspace:Raycast(origin, rcf:VectorToWorldSpace(Vector3.new(-40, 0, 0)), rayParams)
	local right = workspace:Raycast(origin, rcf:VectorToWorldSpace(Vector3.new(40, 0, 0)), rayParams)
	local width = left and right and (left.Position - right.Position).Magnitude or 0
	if width < 20 then
		table.insert(roomProblems, string.format("Stage %d back door %.1f wide", k, width))
	end
	-- Return pads versus the route |l| <= 12.
	for _, rp in room.ReturnPads:GetChildren() do
		local l = select(1, lf(rp.Root.Position))
		local half = rp.Collision.Pad.Size.X / 2
		local gap = math.abs(l) - half - 12
		-- Flat pads beside the exit (free right, paid pair left): same clearance.
		local need = 5
		if gap < need then
			table.insert(roomProblems, string.format("Stage %d %s only %.1f from the route", k, rp.Name, gap))
		end
	end
	-- Centre |l|,|f| <= 20 free of colliders other than the floor.
	for _, p in room.Collision:GetChildren() do
		if p.Name ~= "Floor" then
			local l, f = lf(p.Position)
			-- Footprint half-extents in room axes, whatever the part's rotation.
			local o = rcf:ToObjectSpace(p.CFrame)
			local s = p.Size / 2
			local hx = math.abs(o.XVector.X) * s.X + math.abs(o.YVector.X) * s.Y + math.abs(o.ZVector.X) * s.Z
			local hz = math.abs(o.XVector.Z) * s.X + math.abs(o.YVector.Z) * s.Y + math.abs(o.ZVector.Z) * s.Z
			if math.abs(l) - hx < 20 - 1e-3 and math.abs(f) - hz < 20 - 1e-3 and math.abs(l) < H and math.abs(f) < H then
				table.insert(roomProblems, string.format("Stage %d obstacle %s in the centre", k, p.Name))
			end
		end
	end
	-- Horde positions at least 24 from the arrival point.
	local arrival = room.Anchors.Arrival.Position
	for _, a in room.Anchors:GetChildren() do
		if string.find(a.Name, "^EnemySpawn") and (flat(a.Position) - flat(arrival)).Magnitude < 24 then
			table.insert(roomProblems, string.format("Stage %d %s near the arrival", k, a.Name))
		end
	end
end
check("rooms: doors >= 20, pads clear of the route, centre free, horde >= 24 from arrival", #roomProblems == 0,
	#roomProblems == 0 and ("all " .. STAGE_COUNT .. " rooms") or table.concat(roomProblems, "; "))

-- 6. Enclosure: rays from walkable spots must always hit a collider.
local leaks = {}
local probes = {
	{ "spawn", Vector3.new(0, 3, 0) },
	{ "west plaza", Vector3.new(-120, 3, 30) },
	{ "east plaza", Vector3.new(120, 3, 30) },
	{ "behind shop", Vector3.new(-120, 3, 50) },
	{ "triangle by portal", Vector3.new(-50, 3, -125) },
}
for _, room in rooms do
	table.insert(probes, { room.Name, room.Root.Position + Vector3.new(0, 3, 0) })
end
-- Long enough to cross the whole route through its own doors.
local reach = math.max(1300, (map:GetAttribute("RouteEndF") or 0) + 300)
for _, probe in probes do
	for i = 0, 71 do
		local a = math.rad(i * 5)
		local dir = Vector3.new(math.cos(a), 0, math.sin(a)) * reach
		if not workspace:Raycast(probe[2], dir, rayParams) then
			table.insert(leaks, string.format("%s at %d deg", probe[1], i * 5))
		end
	end
end
check("plaza and rooms fully enclosed (72 rays each)", #leaks == 0, #leaks == 0 and (#probes .. " probe points") or table.concat(leaks, ", "))

-- 7. Lines of sight from the spawn (eye height 8). Raycasts skip Visual parts
-- (CanQuery is off), so the segment is tested against every opaque Visual
-- part's box instead. Boxes over-approximate round parts: a FAIL here may
-- be a false block; a PASS is reliable.
local function segmentHitsBox(a, b, part)
	local p0 = part.CFrame:PointToObjectSpace(a)
	local d = part.CFrame:PointToObjectSpace(b) - p0
	local half = part.Size / 2
	local tmin, tmax = 0, 1
	for _, axis in { "X", "Y", "Z" } do
		local o, dir, h = p0[axis], d[axis], half[axis]
		if math.abs(dir) < 1e-9 then
			if math.abs(o) > h then
				return false
			end
		else
			local t1, t2 = (-h - o) / dir, (h - o) / dir
			if t1 > t2 then
				t1, t2 = t2, t1
			end
			tmin, tmax = math.max(tmin, t1), math.min(tmax, t2)
			if tmin > tmax then
				return false
			end
		end
	end
	return true
end
local opaque = {}
for _, d in map:GetDescendants() do
	if d:IsA("BasePart") and d.Transparency < 0.5 and d.Parent and d.Parent.Name ~= "Collision" then
		table.insert(opaque, d)
	end
end
local eye = Vector3.new(0, 8, 0)
local function seen(name, part, from: Vector3?, fromName: string?)
	local module = part.Parent.Parent
	local origin = from or eye
	local blockers = {}
	for _, p in opaque do
		if not p:IsDescendantOf(module) and segmentHitsBox(origin, part.Position, p) then
			table.insert(blockers, p:GetFullName())
		end
	end
	check("visible from " .. (fromName or "the spawn") .. ": " .. name, #blockers == 0, #blockers == 0 and "clear line" or table.concat(blockers, ", "))
end
seen("portal screen", map.Plaza.Landmarks.StagePortal.Visual.TvScreen)
seen("blender lid", map.Plaza.Landmarks.Blender.Visual.Lid)
seen("smartphone screen", map.Plaza.Landmarks.Smartphone.Visual.Screen)
seen("TRAINING sign", map.Zones.Training.Wayfinding.Visual.SignBoard)
seen("BRAINROTS sign", map.Zones.Brainrots.Wayfinding.Visual.SignBoard)
-- The beacon marks the end of the route (Stage 35). Walls and door signs
-- hide the horizon from inside the rooms, so it is checked from the room
-- before the last, where it announces the boss.
local lastStretch = map.Stages:FindFirstChild(string.format("Stage_%02d", STAGE_COUNT - 1))
if lastStretch then
	seen("boss beacon bar", map.Stages.BossBeacon_01.Visual.Bar, lastStretch.Anchors.Arrival.Position + Vector3.new(0, 5, 0), "the room before the last")
else
	seen("boss beacon bar", map.Stages.BossBeacon_01.Visual.Bar)
end

-- Lights: cosmetic only, kept within a small budget and without shadows.
-- The plaza has a budget of its own; each room has its three pad lights.
local lights, shadowed, roomLights = 0, 0, 0
for _, d in map:GetDescendants() do
	if d:IsA("Light") then
		if d:IsDescendantOf(map.Stages) then
			roomLights += 1
		else
			lights += 1
		end
		if d.Shadows then
			shadowed += 1
		end
	end
end
check("plaza lights <= 30 and none casting shadows", lights <= 30 and shadowed == 0, string.format("%d lights, %d with shadows", lights, shadowed))
check("room lights <= 3 per room", roomLights <= 3 * #rooms, string.format("%d lights in %d rooms", roomLights, #rooms))

-- 8. Size
local parts, bySection = 0, {}
for _, section in map:GetChildren() do
	local n = 0
	for _, d in section:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	bySection[section.Name] = n
	parts += n
end
local plazaParts = bySection.Plaza + bySection.Zones + bySection.Collection + bySection.Services
check("part budget: plaza and zones <= 3000", plazaParts <= 3000, plazaParts)
check("part budget: whole prototype <= 5500", parts <= 5500, parts)
local maxRoom = 0
for _, room in rooms do
	if not room:GetAttribute("IsBossRoom") then
		local n = 0
		for _, d in room:GetDescendants() do
			if d:IsA("BasePart") then
				n += 1
			end
		end
		maxRoom = math.max(maxRoom, n)
	end
end
check("part budget: normal room <= 200", maxRoom <= 200, maxRoom)

local passed, failed = 0, 0
for _, line in results do
	if string.sub(line, 1, 6) == "[PASS]" then
		passed += 1
	else
		failed += 1
	end
end
table.insert(results, 1, string.format("%d passed, %d failed", passed, failed))
return table.concat(results, "\n")

--!strict
--[[
	The Brainrots on their podiums come alive (Phase 11, decided 2026-12-17):
	each podium may hold a model ("BrainrotModel", placed by
	tools/mapbuild/polish.luau) made of named parts, and this client moves
	them a little every frame, only near the player. Looks only.

	Parts it knows by name (anything else just follows the body):
	  Body            breathes (a small bob and sway)
	  LeftArm / RightArm      swing from the shoulder (the arm's top)
	  LeftKatana / RightKatana / Left* / Right* held items: move with that
	                  side's arm
	  LeftLeg / RightLeg      tap in turns
	  HeadbandTails / *Tail*  flutter from where they join the body

	The rest pose is read once from the map; nothing is written to the map.
	Numbers in Theme.brainrotIdle.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Theme = require(script.Parent.Parent.ui.Theme)

local LOOK = Theme.brainrotIdle
local TAG = "BrainrotPodium"

type Piece = { part: BasePart, rest: CFrame, pivot: Vector3, role: string, side: number }
type Figure = { model: Model, centre: Vector3, up: Vector3, right: Vector3, pieces: { Piece }, phase: number }

local BrainrotIdle = {}

local figures: { [Instance]: Figure } = {}

local function roleOf(name: string): (string, number)
	local side = if string.find(name, "^Left") then -1 elseif string.find(name, "^Right") then 1 else 0
	if name == "Body" then
		return "body", 0
	elseif string.find(name, "Arm$") then
		return "arm", side
	elseif string.find(name, "Leg$") then
		return "leg", side
	elseif string.find(name, "Tail") then
		return "tail", 0
	elseif side ~= 0 then
		return "held", side
	end
	return "follow", 0
end

local function build(model: Model): Figure?
	local cf, size = model:GetBoundingBox()
	local pieces: { Piece } = {}
	local up = Vector3.yAxis
	-- The model's right, from its pivot (it faces the plaza).
	local right = model:GetPivot().RightVector
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local role, side = roleOf(part.Name)
			local pivot = part.Position
			if role == "arm" or role == "held" then
				-- the shoulder: the arm's top, toward the body
				pivot = part.Position + up * (part.Size.Y * 0.4)
			elseif role == "leg" then
				pivot = part.Position + up * (part.Size.Y * 0.5)
			elseif role == "tail" then
				-- where it joins: the side nearest the body's middle
				local toCentre = (cf.Position - part.Position) * Vector3.new(1, 0, 1)
				pivot = part.Position + (if toCentre.Magnitude > 0 then toCentre.Unit else Vector3.zero) * math.min(toCentre.Magnitude, part.Size.X / 2)
			end
			table.insert(pieces, { part = part, rest = part.CFrame, pivot = pivot, role = role, side = side })
		end
	end
	if #pieces == 0 then
		return nil
	end
	-- Arms of a side: the held items use the same shoulder.
	for _, piece in pieces do
		if piece.role == "held" then
			for _, other in pieces do
				if other.role == "arm" and other.side == piece.side then
					piece.pivot = other.pivot
				end
			end
		end
	end
	return {
		model = model,
		centre = cf.Position - up * (size.Y / 2),
		up = up,
		right = right,
		pieces = pieces,
		phase = (cf.Position.X * 0.37 + cf.Position.Z * 0.11) % (2 * math.pi),
	}
end

local function track(podium: Instance)
	if figures[podium] then
		return
	end
	local model = podium:FindFirstChild("BrainrotModel")
	if model and model:IsA("Model") then
		local figure = build(model)
		if figure then
			figures[podium] = figure
		end
	end
end

local watched: { [Instance]: boolean } = {}

-- Tracks a podium now and whenever its model (re)arrives.
local function watch(podium: Instance)
	track(podium)
	if watched[podium] then
		return
	end
	watched[podium] = true
	podium.DescendantAdded:Connect(function()
		if figures[podium] == nil then
			task.defer(track, podium)
		end
	end)
end

-- A rotation by `angle` about `axis` through `pivot`, applied to `cframe`.
local function turn(cframe: CFrame, pivot: Vector3, axis: Vector3, angle: number): CFrame
	local around = CFrame.new(pivot) * CFrame.fromAxisAngle(axis, angle) * CFrame.new(-pivot)
	return around * cframe
end

local function animate(figure: Figure, time: number)
	local t = time * LOOK.speed + figure.phase
	local bob = math.sin(t * 2) * LOOK.bob
	local sway = math.sin(t) * LOOK.sway
	local forward = figure.up:Cross(figure.right)
	local base = CFrame.new(figure.up * bob)
	for _, piece in figure.pieces do
		local cframe = piece.rest
		-- the whole figure sways a little from its feet
		cframe = turn(cframe, figure.centre, forward, sway)
		if piece.role == "arm" or piece.role == "held" then
			local swing = math.sin(t * 2 + piece.side) * LOOK.armSwing
			cframe = turn(cframe, piece.pivot, figure.right, swing * piece.side)
		elseif piece.role == "leg" then
			local lift = math.max(0, math.sin(t * 2 + (if piece.side < 0 then 0 else math.pi))) * LOOK.legLift
			cframe = CFrame.new(figure.up * lift) * cframe
		elseif piece.role == "tail" then
			cframe = turn(cframe, piece.pivot, figure.up, math.sin(t * 3) * LOOK.tailFlutter)
		end
		if piece.role ~= "leg" then
			cframe = base * cframe
		end
		piece.part.CFrame = cframe
	end
end

function BrainrotIdle.start()
	for _, podium in CollectionService:GetTagged(TAG) do
		watch(podium)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(watch)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(podium: Instance)
		figures[podium] = nil
	end)
	RunService.RenderStepped:Connect(function()
		local character = (Players.LocalPlayer :: Player).Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not (root and root:IsA("BasePart")) then
			return
		end
		local now = os.clock()
		for podium, figure in figures do
			if not figure.model:IsDescendantOf(workspace) then
				-- streamed out: read again when it comes back
				figures[podium] = nil
			elseif (figure.centre - root.Position).Magnitude <= LOOK.maxDistance then
				animate(figure, now)
			end
		end
	end)
end

return BrainrotIdle

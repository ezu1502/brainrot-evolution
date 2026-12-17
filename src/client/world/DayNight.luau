--!strict
--[[
	Applies the cosmetic day/night cycle to this client's Lighting.

	The time comes from workspace:GetServerTimeNow(), so every player sees the
	same sky. Changes to Lighting made here stay on this client and are read by
	no system: progression, rewards, difficulty, movement, spawns and
	activities do not depend on them.

	Inside a Stage room (any model tagged "StageRoom", entry corridor
	included) the light fades in STAGE_FADE seconds to a fixed daytime light,
	so combat always looks the same. Leaving fades back to the cycle. While
	it fades, the sun sweeps forward in time (a sunrise or sunset
	time-lapse) instead of running backwards.

	Phase 11:
	  DayNight.setLowDetail(on)   the Settings' Low Detail Mode: no clouds,
	                              bloom, sun rays or shadows (slower devices)
	  workspace attribute "PreviewClock" (a number, 0 to 24; Studio tests
	  only): the sky shows that hour instead of the cycle's. Cosmetic.
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local DayCycle = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("world"):WaitForChild("DayCycle")) :: any

local UPDATE_INTERVAL = 0.1 -- seconds between Lighting writes
local STAGE_FADE = 1.5 -- seconds to reach or leave the Stage light
local GRADING_NAME = "IdentityGrading"
local STAR_COUNT = 5000 -- the clear night sky (Phase 11)

local DayNight = {}

local stageWeight = 0
local lowDetail = false
local elapsed = 0
local roomBoxes: { [Instance]: { cframe: CFrame, half: Vector3 } } = setmetatable({}, { __mode = "k" }) :: any

local function effect(className: string, name: string?): Instance
	local found = if name then Lighting:FindFirstChild(name) else Lighting:FindFirstChildOfClass(className)
	if found and found:IsA(className) then
		return found
	end
	local created = Instance.new(className)
	created.Name = name or className
	created.Parent = Lighting
	return created
end

local targets: { [string]: Instance } = {}

local function insideStage(position: Vector3): boolean
	for _, room in CollectionService:GetTagged("StageRoom") do
		if not room:IsA("Model") then
			continue
		end
		local box = roomBoxes[room]
		if not box then
			local cframe, size = room:GetBoundingBox()
			box = { cframe = cframe, half = size / 2 }
			roomBoxes[room] = box
		end
		if DayCycle.insideBox(box.cframe, box.half, position) then
			return true
		end
	end
	return false
end

local function playerPosition(): Vector3?
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function write(target: Instance, values: { [string]: any })
	for property, value in values do
		(target :: any)[property] = value
	end
end

local function apply(dt: number)
	local position = playerPosition()
	local goal = if position and insideStage(position) then 1 else 0
	stageWeight = DayCycle.stepWeight(stageWeight, goal, dt, STAGE_FADE)

	local preview = workspace:GetAttribute("PreviewClock")
	local clock = if type(preview) == "number" then preview % 24 else DayCycle.clockAt(workspace:GetServerTimeNow())
	local sample = DayCycle.sample(clock)
	if stageWeight > 0 then
		local progress = DayCycle.smoothstep(stageWeight)
		sample = DayCycle.mix(sample, DayCycle.stage(), progress)
		-- The colours blend as above; the sun itself sweeps forward in time.
		sample.lighting.ClockTime = DayCycle.sweepClock(clock, DayCycle.STAGE_CLOCK, progress, goal == 1)
	end
	write(Lighting, sample.lighting)
	write(targets.atmosphere, sample.atmosphere)
	write(targets.bloom, sample.bloom)
	write(targets.sunRays, sample.sunRays)
	write(targets.grading, sample.grading)
	write(targets.clouds, sample.clouds)
	-- Low Detail Mode: the costly effects off (they keep being driven, so
	-- turning it off shows the right light at once).
	local full = not lowDetail
	for _, name in { "bloom", "sunRays", "clouds" } do
		local target = targets[name] :: any
		if target.Enabled ~= full then
			target.Enabled = full
		end
	end
	if Lighting.GlobalShadows ~= full then
		Lighting.GlobalShadows = full
	end
end

function DayNight.setLowDetail(on: boolean)
	lowDetail = on
end

function DayNight.start()
	targets.atmosphere = effect("Atmosphere")
	targets.bloom = effect("BloomEffect")
	targets.sunRays = effect("SunRaysEffect")
	targets.grading = effect("ColorCorrectionEffect", GRADING_NAME)
	-- Phase 11: the volumetric clouds live under Terrain (made here, on this
	-- client only, if the map has none) and the stars are denser.
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	if clouds == nil then
		clouds = Instance.new("Clouds")
		clouds.Parent = workspace.Terrain
	end
	targets.clouds = clouds :: Instance
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if sky then
		sky.StarCount = STAR_COUNT
	end
	apply(0)
	RunService.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		if elapsed >= UPDATE_INTERVAL then
			local step = elapsed
			elapsed = 0
			apply(step)
		end
	end)
end

return DayNight

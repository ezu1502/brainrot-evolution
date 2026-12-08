-- TEST ONLY. Three plain Training Pads built like the map's (same tag, Index,
-- folders, Surface, Plaque with its static text, PadZone), for places without
-- the map such as the test experience. They exist only in the running game:
-- Stop removes them and nothing is saved.
--
-- During Play, in the SERVER command bar:
--   require(game.ServerStorage.UnitTest.Fixtures.TrainingPads).run()
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local FOLDER = "TestTrainingPads"
local SPACING = 22
local BORDER = Color3.fromHex("34497A")
local LOCKED = Color3.fromHex("8F877C")
local DARK = Color3.fromHex("2A2430")

local Fixture = {}

local function part(name, cframe, size, color, parent)
	local result = Instance.new("Part")
	result.Name = name
	result.Anchored = true
	result.CFrame = cframe
	result.Size = size
	result.Color = color
	result.CanCollide = false
	result.CanTouch = false
	result.Parent = parent
	return result
end

local function folder(name, parent)
	local result = Instance.new("Folder")
	result.Name = name
	result.Parent = parent
	return result
end

-- The static text the map paints on its parts.
local function label(target, face, text)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Label"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	local textLabel = Instance.new("TextLabel")
	textLabel.Size = UDim2.fromScale(1, 1)
	textLabel.BackgroundTransparency = 1
	textLabel.Font = Enum.Font.GothamBlack
	textLabel.TextScaled = true
	textLabel.TextColor3 = Color3.new(1, 1, 1)
	textLabel.Text = text
	textLabel.Parent = gui
	gui.Parent = target
end

-- Builds pads 1 to 3 in a row inside parent; floor is the middle of the row.
function Fixture.build(parent, floor)
	local pads = Instance.new("Folder")
	pads.Name = FOLDER
	for index = 1, 3 do
		local cframe = floor * CFrame.new((index - 2) * SPACING, 0, 0)
		local model = Instance.new("Model")
		model.Name = string.format("TrainingPad_%02d", index)
		model:SetAttribute("Index", index)

		local collision = folder("Collision", model)
		local base = part("Pad", cframe * CFrame.new(0, 0.3, 0), Vector3.new(16, 0.6, 16), BORDER, collision)
		base.Transparency = 1
		base.CanCollide = true

		local visuals = folder("Visual", model)
		part("Border", cframe * CFrame.new(0, 0.3, 0), Vector3.new(16, 0.6, 16), BORDER, visuals)
		local surface = part("Surface", cframe * CFrame.new(0, 0.31, 0), Vector3.new(13, 0.62, 13), LOCKED, visuals)
		label(surface, Enum.NormalId.Top, string.format("%02d", index))
		local plaque = part("Plaque", cframe * CFrame.new(0, 1.7, -8.3), Vector3.new(8, 3.4, 0.6), DARK, visuals)
		label(plaque, Enum.NormalId.Back, string.format("PAD %02d\nREBIRTHS ?", index))

		local anchors = folder("Anchors", model)
		local zone = part("PadZone", cframe * CFrame.new(0, 5, 0), Vector3.new(16, 10, 16), DARK, anchors)
		zone.Transparency = 1
		zone.CanQuery = false

		CollectionService:AddTag(model, "TrainingPad")
		model.Parent = pads
	end
	pads.Parent = parent
	return pads
end

-- Puts the pads on the ground in front of the spawn (running game only).
function Fixture.run()
	assert(RunService:IsStudio() and RunService:IsRunning(), "test pads are only for Play in Studio")
	local old = workspace:FindFirstChild(FOLDER)
	if old then
		old:Destroy()
	end
	local spawn = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
	local ground = if spawn then spawn.Position - Vector3.new(0, spawn.Size.Y / 2, 0) else Vector3.zero
	Fixture.build(workspace, CFrame.new(ground + Vector3.new(0, 0, -30)))
	return "3 test pads created near the spawn"
end

return Fixture

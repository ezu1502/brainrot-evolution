-- TEST ONLY. Three plain Training Pads built like the map's (tag, Index,
-- Anchors/PadZone), for places without the map such as the test experience.
-- They exist only in the running game: Stop removes them and nothing is saved.
--
-- During Play, in the SERVER command bar:
--   require(game.ServerStorage.UnitTest.Fixtures.TrainingPads).run()
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER = "TestTrainingPads"
local SPACING = 22
local COLORS = { Color3.fromHex("16A9E0"), Color3.fromHex("E5338C"), Color3.fromHex("FF8A2A") }

local Fixture = {}

local function part(name, cframe, size, parent)
	local result = Instance.new("Part")
	result.Name = name
	result.Anchored = true
	result.CFrame = cframe
	result.Size = size
	result.Parent = parent
	return result
end

-- Builds pads 1 to 3 in a row inside parent; floor is the middle of the row.
function Fixture.build(parent, floor)
	local Balance = require(ReplicatedStorage.Shared.config.Balance)
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	for index = 1, 3 do
		local row = Balance.trainingPads[index]
		local cframe = floor * CFrame.new((index - 2) * SPACING, 0, 0)
		local model = Instance.new("Model")
		model.Name = string.format("TrainingPad_%02d", index)
		model:SetAttribute("Index", index)

		local surface = part("Surface", cframe * CFrame.new(0, 0.3, 0), Vector3.new(16, 0.6, 16), model)
		surface.Color = COLORS[index]

		local anchors = Instance.new("Folder")
		anchors.Name = "Anchors"
		anchors.Parent = model
		local zone = part("PadZone", cframe * CFrame.new(0, 5, 0), Vector3.new(16, 10, 16), anchors)
		zone.Transparency = 1
		zone.CanCollide = false
		zone.CanTouch = false
		zone.CanQuery = false

		local sign = Instance.new("BillboardGui")
		sign.Size = UDim2.fromOffset(220, 50)
		sign.StudsOffsetWorldSpace = Vector3.new(0, 9, 0)
		sign.AlwaysOnTop = true
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.Font = Enum.Font.GothamBlack
		text.TextSize = 18
		text.TextColor3 = Color3.new(1, 1, 1)
		text.TextStrokeTransparency = 0
		text.Text = `TEST PAD {index}\n{row.rebirths} Rebirths - {row.multiplier}x`
		text.Parent = sign
		sign.Parent = surface

		CollectionService:AddTag(model, "TrainingPad")
		model.Parent = folder
	end
	folder.Parent = parent
	return folder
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

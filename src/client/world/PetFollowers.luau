--!strict
--[[
	Everyone's equipped pets following them (Phase 7), until the 3D models:
	a ball in the rarity's colour per pet, floating behind the character and
	bobbing a little; bigger for a Requiem or a Galaxy. The server publishes
	each player's pets as the attribute "PetLook" ("legendary:0,common:2");
	every client draws all players from it. Purely visual and local.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Theme = require(script.Parent.Parent.ui.Theme)

local LOOK = Theme.pets

local PetFollowers = {}

type Follower = { parts: { BasePart }, look: string }
local followers: { [Player]: Follower } = {}
local folder: Folder? = nil

-- The pets of a look: { { rarity, tier } }.
function PetFollowers.parse(look: unknown): { { rarity: string, tier: number } }
	local result = {}
	if type(look) ~= "string" then
		return result
	end
	for rarity, tier in string.gmatch(look, "(%a+):(%d+)") do
		table.insert(result, { rarity = rarity, tier = tonumber(tier) :: number })
	end
	return result
end

local function rebuild(player: Player, look: string): Follower
	local old = followers[player]
	if old then
		for _, part in old.parts do
			part:Destroy()
		end
	end
	local parts = {}
	for _, pet in PetFollowers.parse(look) do
		local ball = Instance.new("Part")
		ball.Name = `{player.Name}_Pet`
		ball.Shape = Enum.PartType.Ball
		ball.Size = Vector3.one * LOOK.follower * (1 + 0.25 * pet.tier)
		ball.Color = (Theme.rarities :: any)[pet.rarity] or LOOK.hidden
		ball.Material = if pet.tier > 0 then Enum.Material.Neon else Enum.Material.SmoothPlastic
		ball.Anchored = true
		ball.CanCollide = false
		ball.CanQuery = false
		ball.CanTouch = false
		ball.CastShadow = false
		ball.Parent = folder
		table.insert(parts, ball)
	end
	local follower = { parts = parts, look = look }
	followers[player] = follower
	return follower
end

local function step()
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		local look = player:GetAttribute("PetLook")
		local text = if type(look) == "string" then look else ""
		local follower = followers[player]
		if follower == nil or follower.look ~= text then
			follower = rebuild(player, text)
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		for index, part in follower.parts do
			if root and root:IsA("BasePart") then
				local count = #follower.parts
				local side = (index - (count + 1) / 2) * LOOK.followerGap
				local bob = math.sin(now * 3 + index) * 0.3
				local goal = root.CFrame * CFrame.new(side, 1 + bob, 4.5)
				part.CFrame = part.CFrame:Lerp(goal, 0.2)
				part.Transparency = 0
			else
				part.Transparency = 1
			end
		end
	end
	for player, follower in followers do
		if player.Parent == nil then
			for _, part in follower.parts do
				part:Destroy()
			end
			followers[player] = nil
		end
	end
end

function PetFollowers.start()
	local made = Instance.new("Folder")
	made.Name = "PetFollowers"
	made.Parent = workspace
	folder = made
	RunService.RenderStepped:Connect(step)
end

return PetFollowers

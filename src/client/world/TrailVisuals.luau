--!strict
--[[
	Everyone's worn trail (Phase 7), drawn by each client from the player
	attribute "Trail" the server publishes (the id; "" or missing: none): a
	Roblox Trail between two attachments on the character's root, in the
	trail's colours (TrailsPanel.colorsOf). Made only on this client, so it
	never touches the server's characters. A first version: polish later.

	  TrailVisuals.idOf(value) -> string?   (tests) the trail to draw, nil: none
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Trails = require(ReplicatedStorage.Shared.rules.Trails)
local Theme = require(script.Parent.Parent.ui.Theme)
local TrailsPanel = require(script.Parent.Parent.ui.TrailsPanel)

local LOOK = Theme.trails
local CHECK_EVERY = 0.25

local TrailVisuals = {}

function TrailVisuals.idOf(value: unknown): string?
	return if type(value) == "string" and Trails.default.has(value) then value else nil
end

type Drawn = { id: string, root: BasePart, parts: { Instance } }

local drawn: { [Player]: Drawn } = {}

local function drop(player: Player)
	local entry = drawn[player]
	if entry then
		for _, part in entry.parts do
			part:Destroy()
		end
		drawn[player] = nil
	end
end

local function make(id: string, root: BasePart): { Instance }
	local half = LOOK.height / 2
	local top = Instance.new("Attachment")
	top.Name = "TrailTop"
	top.Position = Vector3.new(0, half, 0)
	top.Parent = root
	local bottom = Instance.new("Attachment")
	bottom.Name = "TrailBottom"
	bottom.Position = Vector3.new(0, -half, 0)
	bottom.Parent = root
	local trail = Instance.new("Trail")
	trail.Name = "WornTrail"
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.Color = TrailsPanel.colorsOf(id)
	trail.Lifetime = LOOK.lifetime
	trail.LightEmission = LOOK.lightEmission
	trail.Transparency = NumberSequence.new(0.1, 1)
	trail.WidthScale = NumberSequence.new(1, 0.3)
	trail.Parent = root
	return { trail, top, bottom }
end

local function check()
	for _, player in Players:GetPlayers() do
		local id = TrailVisuals.idOf(player:GetAttribute("Trail"))
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local entry = drawn[player]
		if id == nil or not (root and root:IsA("BasePart")) then
			drop(player)
		elseif entry == nil or entry.id ~= id or entry.root ~= root then
			drop(player)
			drawn[player] = { id = id, root = root, parts = make(id, root) }
		end
	end
	for player in drawn do
		if player.Parent == nil then
			drop(player)
		end
	end
end

function TrailVisuals.start()
	task.spawn(function()
		while true do
			check()
			task.wait(CHECK_EVERY)
		end
	end)
end

return TrailVisuals

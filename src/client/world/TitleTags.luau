--!strict
--[[
	Everyone's equipped title over their head (Phase 7), drawn by each
	client from the player attribute "Title" the server publishes (the id;
	"" or missing: none). The name is in the rarity's colour; Legendary and
	above are bigger, and a Secret shines in several colours (spec: rare
	titles are a status signal). A first version: polish comes later.

	  TitleTags.look(id) -> { text, color, big, secret }?   (tests) nil: none
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Titles = require(ReplicatedStorage.Shared.rules.Titles)
local Theme = require(script.Parent.Parent.ui.Theme)
local TitlesView = require(script.Parent.Parent.state.TitlesView)

local LOOK = Theme.titles
local CHECK_EVERY = 0.25
local BIG: { [string]: boolean } = { legendary = true, mythic = true, secret = true }

local TitleTags = {}

export type Look = { text: string, color: Color3, big: boolean, secret: boolean }

function TitleTags.look(id: unknown): Look?
	if type(id) ~= "string" or not Titles.default.has(id) then
		return nil
	end
	local rarity = Titles.default.title(id).rarity
	return {
		text = TitlesView.nameOf(id),
		color = (Theme.rarities :: any)[rarity] or Theme.colors.white,
		big = BIG[rarity] == true,
		secret = rarity == "secret",
	}
end

type Tag = { gui: BillboardGui, label: TextLabel, id: string, head: BasePart }

local tags: { [Player]: Tag } = {}

local function drop(player: Player)
	local tag = tags[player]
	if tag then
		tag.gui:Destroy()
		tags[player] = nil
	end
end

local function make(player: Player, id: string, look: Look, head: BasePart): Tag
	local gui = Instance.new("BillboardGui")
	gui.Name = `TitleTag_{player.UserId}`
	gui.ResetOnSpawn = false
	gui.Adornee = head
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.MaxDistance = LOOK.tagDistance
	gui.Size = UDim2.fromOffset(LOOK.tagSize.X, LOOK.tagSize.Y)
	gui.StudsOffset = Vector3.new(0, LOOK.tagOffset, 0)
	local label = Instance.new("TextLabel")
	label.Name = "Title"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Theme.font
	label.Text = look.text
	label.TextSize = if look.big then LOOK.tagBigTextSize else LOOK.tagTextSize
	label.TextColor3 = if look.secret then Theme.colors.white else look.color
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.colors.ink
	stroke.Thickness = if look.big then 3 else 2
	stroke.Parent = label
	if look.secret then
		local gradient = Instance.new("UIGradient")
		gradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex("FF3D7F")),
			ColorSequenceKeypoint.new(0.5, Color3.fromHex("3D8BFF")),
			ColorSequenceKeypoint.new(1, Color3.fromHex("FFB400")),
		})
		gradient.Parent = label
	end
	label.Parent = gui
	gui.Parent = (Players.LocalPlayer :: Player):FindFirstChildOfClass("PlayerGui")
	return { gui = gui, label = label, id = id, head = head }
end

local function check()
	for _, player in Players:GetPlayers() do
		local id = player:GetAttribute("Title")
		local look = TitleTags.look(id)
		local character = player.Character
		local head = character and character:FindFirstChild("Head")
		local tag = tags[player]
		if look == nil or not (head and head:IsA("BasePart")) then
			drop(player)
		elseif tag == nil or tag.id ~= id or tag.head ~= head then
			drop(player)
			tags[player] = make(player, id :: string, look, head)
		end
	end
	for player in tags do
		if player.Parent == nil then
			drop(player)
		end
	end
end

function TitleTags.start()
	task.spawn(function()
		while true do
			check()
			task.wait(CHECK_EVERY)
		end
	end)
end

return TitleTags

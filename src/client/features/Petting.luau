--!strict
--[[
	Pets on the client (Phase 7). The server decides everything; this only
	asks and shows:
	  * the HUD's Pets button opens the PETS panel (board 20); its buttons
	    ask PetEquip, PetUnequip, PetEquipBest, PetSell;
	  * near an egg stand its small card shows (board 21): Open 1 / 3 / 10
	    ask OpenEgg, Auto Hatch asks SetAutoHatch (paid);
	  * near the Pet Fuser its panel opens by itself and closes when the
	    player walks away (decided 2026-12-11); closed by hand, it stays
	    closed until the player comes back;
	  * the reveal after hatching or fusing, and other players' big rolls.
	  * a paid egg (Robux, Phase 9): its Open buttons also ask OpenEgg (the
	    server checks and opens Roblox's purchase); USE (n) opens eggs kept
	    for later (UseCredit). Where paid random items are not allowed
	    (the server's PaidRandomAllowed attribute, from PolicyService) the
	    stand is hidden on this screen and its card never shows.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Pets = require(ReplicatedStorage.Shared.rules.Pets)
local Net = require(script.Parent.Parent.platform.Net)
local Store = require(script.Parent.Parent.platform.Store)
local ShownState = require(script.Parent.Parent.state.ShownState)
local PetsView = require(script.Parent.Parent.state.PetsView)
local Hud = require(script.Parent.Parent.ui.Hud)
local PetsPanel = require(script.Parent.Parent.ui.PetsPanel)
local EggCard = require(script.Parent.Parent.ui.EggCard)
local PetMoments = require(script.Parent.Parent.ui.PetMoments)
local Theme = require(script.Parent.Parent.ui.Theme)

local LOOK = Theme.pets
local CHECK_EVERY = 0.2

local Petting = {}

-- Paid random items allowed for this player (PolicyService, on the server).
local function paidAllowed(): boolean
	local player = Players.LocalPlayer
	return player ~= nil and player:GetAttribute("PaidRandomAllowed") == true
end

local function isPaidIndex(index: number): boolean
	local egg = Pets.default.eggAt(index)
	return egg ~= nil and Pets.default.isPaidEgg(egg)
end

-- Hides (or shows again) a paid egg's stand on this screen only.
local function showStand(model: Instance, shown: boolean)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = if shown then 0 else 1
			part.CanCollide = shown and part:GetAttribute("WasCollidable") ~= false
		end
	end
end

local autoHatch = { owned = false, index = nil :: number? }
local cards: { [Instance]: { card: EggCard.Card, index: number, part: BasePart } } = {}
local fuserDismissed = false
local lastPets: any = nil

local function data(): (any, string?)
	local shown = ShownState.current()
	return shown and shown.data, shown and shown.status
end

local function rootPosition(): Vector3?
	local character = (Players.LocalPlayer :: Player).Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

local waiting: { [Instance]: RBXScriptConnection } = {}

local function trackStand(model: Instance)
	if cards[model] then
		return
	end
	local index = model:GetAttribute("Index")
	local part = model:FindFirstChild("Prompt", true)
	if type(index) ~= "number" or Pets.default.eggAt(index) == nil then
		return
	end
	if not (part and part:IsA("BasePart")) then
		-- Streaming: the stand can arrive before its parts; try again when
		-- they do.
		if not waiting[model] then
			waiting[model] = model.DescendantAdded:Connect(function()
				trackStand(model)
			end)
		end
		return
	end
	if waiting[model] then
		waiting[model]:Disconnect()
		waiting[model] = nil
	end
	local card = EggCard.new(index, part)
	card.onOpen(function(at: number, count: number)
		Net.send("OpenEgg", at, count)
	end)
	card.onUse(function(at: number)
		local egg = Pets.default.eggAt(at)
		if egg then
			Net.send("UseCredit", egg)
		end
	end)
	if isPaidIndex(index) then
		for _, piece in model:GetDescendants() do
			if piece:IsA("BasePart") and piece:GetAttribute("WasCollidable") == nil then
				piece:SetAttribute("WasCollidable", piece.CanCollide)
			end
		end
		showStand(model, paidAllowed())
	end
	card.onAutoHatch(function(at: number)
		if not autoHatch.owned then
			Store.buy("autoHatch") -- Roblox's purchase window (Phase 9)
			return
		end
		Net.send("SetAutoHatch", if autoHatch.index == at then 0 else at)
	end)
	cards[model] = { card = card, index = index, part = part }
end

local function fuserPart(): BasePart?
	for _, model in CollectionService:GetTagged("PetFuser") do
		local part = model:FindFirstChild("Prompt", true)
		if part and part:IsA("BasePart") then
			return part
		end
	end
	return nil
end

-- Cards near the player, and the Fuser panel.
local function check()
	local position = rootPosition()
	local current, status = data()
	-- Only one card at a time: the nearest egg within reach (user, 2026-12-12).
	local nearest, nearestDistance = nil, math.huge
	if position and current then
		for model, entry in cards do
			local distance = (position - entry.part.Position).Magnitude
			local hidden = isPaidIndex(entry.index) and not paidAllowed()
			if not hidden and distance <= LOOK.eggReach and distance < nearestDistance then
				nearest, nearestDistance = model, distance
			end
		end
	end
	for model, entry in cards do
		local near = model == nearest
		entry.card.setVisible(near)
		if near then
			local egg = PetsView.egg(current, entry.index, status)
			if egg then
				entry.card.render(egg, { owned = autoHatch.owned, on = autoHatch.index == entry.index })
			end
		end
	end
	local fuser = fuserPart()
	local nearFuser = position ~= nil and fuser ~= nil and (position - fuser.Position).Magnitude <= LOOK.fuserReach
	if nearFuser and current then
		if not PetsPanel.fuserOpen() and not fuserDismissed then
			PetsPanel.renderFuser(PetsView.fusions(current))
			PetsPanel.openFuser(function()
				-- Closed while still near (by hand): stay closed until back.
				local again = rootPosition()
				local part = fuserPart()
				if again and part and (again - part.Position).Magnitude <= LOOK.fuserReach then
					fuserDismissed = true
				end
			end)
		end
	else
		fuserDismissed = false
		if PetsPanel.fuserOpen() then
			PetsPanel.closeFuser()
		end
	end
end

local function revealList(pets: any): { { name: string, rarity: string, tier: number } }
	local list = {}
	for _, pet in pets do
		if type(pet) == "table" and type(pet.species) == "string" and Pets.default.hasSpecies(pet.species) then
			table.insert(list, { name = PetsView.nameOf(pet.species), rarity = Pets.default.species(pet.species).rarity, tier = pet.tier or 0 })
		end
	end
	return list
end

function Petting.init()
	-- A Game Pass bought (or the test experience's free access turned off).
	Store.onChange(function()
		autoHatch.owned = Store.owns("autoHatch")
		if not autoHatch.owned and autoHatch.index ~= nil then
			Net.send("SetAutoHatch", 0)
		end
	end)
	PetsPanel.on("equip", function(uid: string)
		Net.send("PetEquip", uid)
	end)
	PetsPanel.on("unequip", function(uid: string)
		Net.send("PetUnequip", uid)
	end)
	PetsPanel.on("sell", function(uid: string)
		Net.send("PetSell", uid)
	end)
	PetsPanel.on("equipBest", function()
		Net.send("PetEquipBest")
	end)
	PetsPanel.on("fuse", function(species: string, tier: number)
		Net.send("PetFuse", species, tier)
	end)
	Net.on("PetHatched", function(payload: any)
		if type(payload) == "table" and type(payload.pets) == "table" then
			-- The egg's colour is its stand's card colour.
			local color = LOOK.eggHeaders[1]
			for index = 1, Pets.default.eggCount() do
				if Pets.default.eggAt(index) == payload.egg then
					color = LOOK.eggHeaders[index] or color
				end
			end
			PetMoments.hatch(color, revealList(payload.pets), autoHatch.index ~= nil)
		end
	end)
	Net.on("PetFused", function(payload: any)
		if type(payload) == "table" then
			PetMoments.reveal(revealList({ payload }))
		end
	end)
	Net.on("LuckyRoll", function(payload: any)
		-- Titles are announced by client/features/Titling.
		if type(payload) == "table" and type(payload.name) == "string" and type(payload.rarity) == "string" and payload.kind ~= "title" then
			local item = if type(payload.item) == "string" then PetsView.nameOf(payload.item) else nil
			PetMoments.announce(payload.name, payload.rarity, item)
		end
	end)
	Net.on("AutoHatchState", function(payload: any)
		if type(payload) == "table" then
			autoHatch.owned = payload.owned == true
			autoHatch.index = if type(payload.index) == "number" then payload.index else nil
		end
	end)
	-- The panels follow the pets (the pets section only changes with them).
	ShownState.subscribe(function(shown)
		local pets = shown.data and shown.data.pets
		if pets == nil or pets == lastPets then
			return
		end
		lastPets = pets
		if PetsPanel.inventoryOpen() then
			PetsPanel.renderInventory(PetsView.inventory(shown.data))
		end
		if PetsPanel.fuserOpen() then
			PetsPanel.renderFuser(PetsView.fusions(shown.data))
		end
	end)
	CollectionService:GetInstanceAddedSignal("EggStand"):Connect(trackStand)
	CollectionService:GetInstanceRemovedSignal("EggStand"):Connect(function(model: Instance)
		local entry = cards[model]
		if entry then
			entry.card.destroy()
			cards[model] = nil
		end
		if waiting[model] then
			waiting[model]:Disconnect()
			waiting[model] = nil
		end
	end)
end

function Petting.start()
	local button = Hud.button("pets")
	assert(button, "the HUD has no Pets button")
	button.Activated:Connect(function()
		local current = data()
		if current then
			PetsPanel.renderInventory(PetsView.inventory(current))
			PetsPanel.openInventory()
		end
	end)
	for _, model in CollectionService:GetTagged("EggStand") do
		trackStand(model)
	end
	local player = Players.LocalPlayer
	if player then
		player:GetAttributeChangedSignal("PaidRandomAllowed"):Connect(function()
			for model, entry in cards do
				if isPaidIndex(entry.index) then
					showStand(model, paidAllowed())
				end
			end
		end)
	end
	Net.send("SetAutoHatch", 0) -- learns whether Auto Hatch is owned
	task.spawn(function()
		while true do
			task.wait(CHECK_EVERY)
			check()
		end
	end)
end

return table.freeze(Petting)

--!strict
--[[
	The SHOP on the client (Phase 9). The server decides; this only asks and
	shows:
	  * the HUD's Shop button opens the SHOP panel (board 26);
	  * a Game Pass or exclusive trail opens Roblox's purchase (Store.buy);
	  * a paid egg opens its card with every chance in the middle of the
	    screen (Roblox's rule: the odds before buying); its Open buttons ask
	    BuyPaidEgg (the server checks PolicyService and opens the purchase),
	    USE (n) opens eggs kept for later (UseCredit);
	  * a potion asks BuyPotion (the server takes the Trophies).
	Where paid random items are not allowed (PaidRandomAllowed, from the
	server), the paid eggs are not in the shop.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Pets = require(ReplicatedStorage.Shared.rules.Pets)
local Net = require(script.Parent.Parent.platform.Net)
local Store = require(script.Parent.Parent.platform.Store)
local ShownState = require(script.Parent.Parent.state.ShownState)
local ShopView = require(script.Parent.Parent.state.ShopView)
local PetsView = require(script.Parent.Parent.state.PetsView)
local Hud = require(script.Parent.Parent.ui.Hud)
local ShopPanel = require(script.Parent.Parent.ui.ShopPanel)
local EggCard = require(script.Parent.Parent.ui.EggCard)

local Shopping = {}

-- The paid eggs' cards opened from the shop, by stand index (made once).
local eggCards: { [number]: EggCard.Card } = {}
local shownEgg: number? = nil

local function paidAllowed(): boolean
	local player = Players.LocalPlayer
	return player ~= nil and player:GetAttribute("PaidRandomAllowed") == true
end

local function hideEgg()
	if shownEgg then
		local card = eggCards[shownEgg]
		if card then
			card.setVisible(false)
		end
		shownEgg = nil
	end
end

local function refresh()
	local shown = ShownState.current()
	if not shown or not shown.data then
		return
	end
	if ShopPanel.isOpen() then
		ShopPanel.render(ShopView.screen(shown.data, Store.owns, paidAllowed()))
	end
	local index = shownEgg
	if index then
		local egg = PetsView.egg(shown.data, index, shown.status)
		local card = eggCards[index]
		if egg and card and paidAllowed() then
			card.render(egg, { owned = false, on = false })
		else
			hideEgg()
		end
	end
end

local function showEgg(index: number)
	local egg = Pets.default.eggAt(index)
	if egg == nil or not Pets.default.isPaidEgg(egg) or not paidAllowed() then
		return
	end
	hideEgg()
	local card = eggCards[index]
	if card == nil then
		local made = EggCard.newScreen(index)
		made.onOpen(function(at: number, count: number)
			Net.send("BuyPaidEgg", at, count)
		end)
		made.onUse(function(at: number)
			local id = Pets.default.eggAt(at)
			if id then
				Net.send("UseCredit", id)
			end
		end)
		eggCards[index] = made
		card = made
	end
	shownEgg = index
	refresh()
	if shownEgg == index then
		(card :: EggCard.Card).setVisible(true)
	end
end

function Shopping.init()
	ShopPanel.on("buy", function(key: string)
		if not Store.owns(key) then
			Store.buy(key)
		end
	end)
	ShopPanel.on("egg", function(index: number)
		showEgg(index)
	end)
	ShopPanel.on("potion", function(kind: string)
		Net.send("BuyPotion", kind)
	end)
	Store.onChange(refresh)
	ShownState.subscribe(function()
		refresh()
	end)
end

function Shopping.start()
	local button = Hud.button("shop")
	assert(button, "the HUD has no Shop button")
	button.Activated:Connect(function()
		local shown = ShownState.current()
		if shown and shown.data then
			ShopPanel.open(hideEgg)
			refresh()
		end
	end)
	local player = Players.LocalPlayer
	if player then
		player:GetAttributeChangedSignal("PaidRandomAllowed"):Connect(refresh)
	end
end

return table.freeze(Shopping)

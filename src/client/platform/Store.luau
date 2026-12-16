--!strict
--[[
	Robux purchases on the client (Phase 9). The server decides what a
	purchase gives; this only shows prices, knows what the player has, and
	opens Roblox's purchase window.

	  Store.priceText(key) -> "R$ 249"   from Shared.config.Products
	  Store.owns(key) -> boolean         a Game Pass the server says the
	                                     player has ("Passes")
	  Store.onChange(callback)           when that changes
	  Store.buy(key)                     Roblox's purchase window, or, where
	                                     the item is not on sale (no id: the
	                                     Dev Test), a notice
	  Store.setOwned(list)               (tests) what the server would say
	  Store.nameOf(key) -> string
	The server may ask to open the purchase ("BuyPrompt": a paid choice
	with no access and no credit) and tells when one was given
	("Purchased": a short thank-you notice).
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Labels = require(ReplicatedStorage.Shared.content.Labels)
local Products = require(ReplicatedStorage.Shared.config.Products)
local Net = require(script.Parent.Net)

local Store = {}

local owned: { [string]: boolean } = {}
local listeners: { () -> () } = {}
local noticeShown: ((text: string) -> ())? = nil

local function rowOf(key: string): any
	return (Products.passes :: any)[key] or (Products.products :: any)[key]
end

function Store.priceText(key: string): string
	local row = rowOf(key)
	return if row then string.format(Labels.store.price, row.price) else "?"
end

function Store.nameOf(key: string): string
	local row = rowOf(key)
	return if row then row.name else key
end

function Store.owns(key: string): boolean
	return owned[key] == true
end

function Store.onChange(callback: () -> ())
	table.insert(listeners, callback)
end

function Store.setOwned(list: { string })
	table.clear(owned)
	for _, key in list do
		owned[key] = true
	end
	for _, listener in listeners do
		listener()
	end
end

-- Where the "not on sale here" notice goes (the HUD's notices).
function Store.setNotice(show: (text: string) -> ())
	noticeShown = show
end

function Store.buy(key: string)
	local ids = (Products.ids :: any)[game.GameId]
	local isPass = (Products.passes :: any)[key] ~= nil
	local id = ids and (if isPass then ids.passes[key] else ids.products[key])
	local player = Players.LocalPlayer :: Player
	if type(id) ~= "number" or id <= 0 then
		local show = noticeShown
		if show then
			show(Labels.store.notYet)
		end
		return
	end
	if isPass then
		MarketplaceService:PromptGamePassPurchase(player, id)
	else
		MarketplaceService:PromptProductPurchase(player, id)
	end
end

function Store.init()
	Net.on("BuyPrompt", function(payload: any)
		if type(payload) == "table" and type(payload.key) == "string" and rowOf(payload.key) then
			Store.buy(payload.key)
		end
	end)
	Net.on("Purchased", function(payload: any)
		local show = noticeShown
		if show and type(payload) == "table" and type(payload.key) == "string" then
			show(string.format(Labels.store.thanks, Store.nameOf(payload.key)))
		end
	end)
	Net.on("Passes", function(payload: any)
		if type(payload) == "table" and type(payload.owned) == "table" then
			local list = {}
			for _, key in payload.owned do
				if type(key) == "string" then
					table.insert(list, key)
				end
			end
			Store.setOwned(list)
		end
	end)
end

return Store

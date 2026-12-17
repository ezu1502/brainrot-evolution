--!strict
--[[
	Robux purchases of Developer Products (Phase 9, decided 2026-12-15): the
	one place that answers Roblox's ProcessReceipt. A purchase is confirmed
	to Roblox ONLY once it was given and SAVED, and each receipt is kept in
	the data, so a purchase Roblox sends again is never given twice and one
	whose save failed is tried again later (Roblox retries).

	  Purchases.new(dependencies) -> purchases
	  purchases.handle(key, handler)   what product `key` gives: handler = {
	      sections = { ... } the data sections it changes (besides
	      "purchases"), give = function(player, draft) ... end (may refuse
	      with error: then nothing is given, Roblox is told to retry),
	      after = function(player)? (messages, once given and saved) }
	  purchases.processReceipt(info) -> Enum.ProductPurchaseDecision
	  purchases.grantKey(player, key, receiptId, spent?) -> Enum.ProductPurchaseDecision
	      the same, from a product key (processReceipt's own path; the test
	      tool TestBuy uses it to simulate a purchase, with nothing spent).
	      `spent`: the Robux paid (the receipt's CurrencySpent), added to
	      the Robux Spent ranking with the receipt (Phase 10)
	  purchases.productKey(id) -> key?

	Dependencies are injected so tests can run it without Roblox services:
	  playerData  { get, update(player, mutator, sections), commit(player) -> boolean }
	  playerOf    (userId) -> Player?
	  productIds  { [key] = id }        this game's Developer Products
	  now         () -> number          unix seconds
	  log         (message)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Stats = require(ReplicatedStorage.Shared.rules.Stats)

export type Handler = {
	sections: { string },
	give: (player: Player, draft: any) -> (),
	after: ((player: Player) -> ())?,
}

export type Dependencies = {
	read playerData: {
		read get: (player: Player) -> any,
		read update: (player: Player, mutator: (draft: any) -> (), sections: { string }?) -> boolean,
		read commit: (player: Player) -> boolean,
	},
	read playerOf: (userId: number) -> Player?,
	read productIds: { [string]: number },
	read now: () -> number,
	read log: (message: string) -> (),
}

local Purchases = {}

-- How many receipts a player's data keeps (the newest). Roblox retries a
-- receipt until it is granted, so old ones are never sent again.
Purchases.KEEP = 100

function Purchases.new(dependencies: Dependencies)
	local playerData = dependencies.playerData
	local handlers: { [string]: Handler } = {}
	local keys: { [number]: string } = {}
	for key, id in dependencies.productIds do
		if type(id) == "number" and id > 0 then
			keys[id] = key
		end
	end

	local purchases = {}

	function purchases.handle(key: string, handler: Handler)
		assert(handlers[key] == nil, `Purchases: {key} already has a handler`)
		handlers[key] = handler
	end

	function purchases.productKey(id: number): string?
		return keys[id]
	end

	-- Keeps the newest receipts only.
	local function prune(receipts: { [string]: number })
		local list: { { id: string, at: number } } = {}
		for id, at in receipts do
			table.insert(list, { id = id, at = at })
		end
		if #list <= Purchases.KEEP then
			return
		end
		table.sort(list, function(a: { id: string, at: number }, b: { id: string, at: number }): boolean
			return a.at > b.at
		end)
		for index = Purchases.KEEP + 1, #list do
			receipts[list[index].id] = nil
		end
	end

	function purchases.grantKey(player: Player, key: string, receiptId: string, spent: number?): Enum.ProductPurchaseDecision
		local NOT_YET = Enum.ProductPurchaseDecision.NotProcessedYet
		local handler = handlers[key]
		if handler == nil then
			dependencies.log(`[Purchases] {key} has nothing to give yet`)
			return NOT_YET
		end
		local data = playerData.get(player)
		if data == nil then
			return NOT_YET
		end
		local receipt = receiptId
		if data.purchases.receipts[receipt] == nil then
			local sections = table.clone(handler.sections)
			table.insert(sections, "purchases")
			local ok, given = pcall(playerData.update, player, function(draft: any)
				assert(draft.purchases.receipts[receipt] == nil, "already given")
				handler.give(player, draft)
				draft.purchases.receipts[receipt] = dependencies.now()
				if spent then
					Stats.addRobuxSpent(draft, spent)
				end
				prune(draft.purchases.receipts)
			end, sections)
			if not ok or not given then
				dependencies.log(`[Purchases] {key} for {player.Name} not given: {if ok then "data not ready" else tostring(given)}`)
				return NOT_YET
			end
		end
		-- Given (now or before): confirmed only once it is stored.
		if not playerData.commit(player) then
			dependencies.log(`[Purchases] {key} for {player.Name} given but not saved yet: Roblox will retry`)
			return NOT_YET
		end
		if handler.after then
			handler.after(player)
		end
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	function purchases.processReceipt(info: any): Enum.ProductPurchaseDecision
		local key = if type(info) == "table" then keys[info.ProductId] else nil
		local player = if type(info) == "table" then dependencies.playerOf(info.PlayerId) else nil
		if key == nil or player == nil then
			-- Not ours to give now (unknown product, player not here): Roblox
			-- sends it again later.
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		local spent = if type(info.CurrencySpent) == "number" then info.CurrencySpent else nil
		return purchases.grantKey(player, key, tostring(info.PurchaseId), spent)
	end

	return table.freeze(purchases)
end

return table.freeze(Purchases)

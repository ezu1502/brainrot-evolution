--!strict
--[[
	What a player has bought: the only place that answers it, so putting a
	paywall in front of something is a change here, not in the features.

	  Entitlements.has(player, "opAuto") -> boolean
	  Entitlements.load(player)        asks Roblox which Game Passes the player
	                                   has (yields; on joining; asks again
	                                   those Roblox did not answer)
	  Entitlements.grant(player, name) a pass just bought (Roblox's purchase
	                                   finished)
	  Entitlements.forget(player)      on leaving
	  Entitlements.passKey(id) -> key? the pass a Roblox id is
	  Entitlements.owned(player) -> { key }   every pass the player has now
	                                   (bought, or free in the test experience)
	  Entitlements.onChange(callback(player))  after load and grant (Main
	                                   tells the client)
	  Entitlements.new(universeId, dependencies?)   the same rules for another
	                                   universe (tests)

	Game Passes (Phase 9): a key of Shared.config.Products.passes, owned when
	Roblox says so (UserOwnsGamePassAsync, asked once per session and cached).

	TEST experience only: everything in FREE_FOR_TESTING is granted to
	everyone, so the game can be tried without buying. A player with the
	attribute "TestPaid" set to true there sees the paid game instead, to try
	the purchases (Studio purchases are test ones); the test tools stay on
	for them (TestBuy is how they buy there). Any other experience, the
	public game included, grants only what was bought, so the free access
	cannot leak by publishing.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Products = require(ReplicatedStorage.Shared.config.Products)

-- "Brainrot - Dev Test". A universe id is public, not a secret.
local TEST_UNIVERSES: { [number]: boolean } = {
	[10780131646] = true,
}
local FREE_FOR_TESTING: { [string]: boolean } = {
	opAuto = true, -- the 20 Hz OP auto-clicker
	revive = true, -- "You Died!": back on the spot
	clearStage = true, -- "You Died!": the rest of the horde defeated
	returnPad2x = true, -- the Return Pad that pays 2x
	returnPad10x = true, -- the Return Pad that pays 10x
	testTools = true, -- set Power or Rebirths for a session (never saved)
	autoHatch = true, -- eggs opened one after another (Phase 7)
}

export type Dependencies = {
	-- Whether the player owns that Game Pass id (may yield or error).
	read ownsPass: (player: Player, passId: number) -> boolean,
	-- Whether a tester asked to see the paid game ("TestPaid").
	read testPaid: (player: Player) -> boolean,
	-- (tests) the pass ids instead of this universe's in Products.ids.
	read passIds: { [string]: number }?,
	-- Waits between the rounds of a load (may yield). Default task.wait.
	read wait: ((seconds: number) -> ())?,
	read log: ((message: string) -> ())?,
}

local Entitlements = {}

-- Seconds before each new try of the passes Roblox did not answer.
Entitlements.RETRY_WAITS = table.freeze({ 2, 5, 15, 30 })

function Entitlements.new(universeId: number, dependencies: Dependencies?)
	local testing = TEST_UNIVERSES[universeId] == true
	local deps: Dependencies = dependencies or {
		ownsPass = function(player: Player, passId: number): boolean
			return MarketplaceService:UserOwnsGamePassAsync(player.UserId, passId)
		end,
		testPaid = function(player: Player): boolean
			return typeof(player) == "Instance" and player:GetAttribute("TestPaid") == true
		end,
	}
	local ids = (Products.ids :: any)[universeId]
	local given = deps.passIds
	local passIds: { [string]: number } = {}
	local passKeys: { [number]: string } = {}
	for key in Products.passes :: { [string]: any } do
		local id = if given then given[key] else ids and ids.passes[key]
		if type(id) == "number" and id > 0 then
			passIds[key] = id
			passKeys[id] = key
		end
	end
	local owned: { [Player]: { [string]: boolean } } = {}
	local listeners: { (player: Player) -> () } = {}

	local function changed(player: Player)
		for _, listener in listeners do
			listener(player)
		end
	end

	local entitlements = {}

	function entitlements.has(player: Player, entitlement: string): boolean
		if testing and FREE_FOR_TESTING[entitlement] == true then
			-- TestPaid shows the paid game, but the test tools themselves
			-- (TestBuy among them) stay on.
			if entitlement == "testTools" or not deps.testPaid(player) then
				return true
			end
		end
		local mine = owned[player]
		return mine ~= nil and mine[entitlement] == true
	end

	-- Phase 10.5: a question Roblox does not answer (an outage) is asked
	-- again after each of RETRY_WAITS, so a pass bought is not missing for
	-- the whole session; a pass confirmed is never taken back. Stops if the
	-- player leaves (forget).
	function entitlements.load(player: Player)
		local mine = owned[player] or {}
		owned[player] = mine
		local wait = deps.wait or task.wait
		local log = deps.log or warn
		local asking: { [string]: number } = table.clone(passIds)
		for round = 1, #Entitlements.RETRY_WAITS + 1 do
			if round > 1 then
				wait(Entitlements.RETRY_WAITS[round - 1])
				if owned[player] ~= mine then
					return -- gone
				end
			end
			local failed: { [string]: number } = {}
			local found = false
			for key, id in asking do
				local ok, result = pcall(deps.ownsPass, player, id)
				if owned[player] ~= mine then
					return -- left while Roblox answered
				end
				if not ok then
					failed[key] = id
				elseif result == true and not mine[key] then
					mine[key] = true
					found = true
				end
			end
			if round == 1 or found then
				changed(player)
			end
			if next(failed) == nil then
				return
			end
			asking = failed
		end
		local names = {}
		for key in asking do
			table.insert(names, key)
		end
		log(`[Entitlements] could not check {table.concat(names, ", ")} for {player.Name}`)
	end

	function entitlements.grant(player: Player, entitlement: string)
		local mine = owned[player] or {}
		owned[player] = mine
		mine[entitlement] = true
		changed(player)
	end

	function entitlements.forget(player: Player)
		owned[player] = nil
	end

	function entitlements.passKey(id: number): string?
		return passKeys[id]
	end

	function entitlements.owned(player: Player): { string }
		local list = {}
		for key in Products.passes :: { [string]: any } do
			if entitlements.has(player, key) then
				table.insert(list, key)
			end
		end
		table.sort(list)
		return list
	end

	function entitlements.onChange(callback: (player: Player) -> ())
		table.insert(listeners, callback)
	end

	return table.freeze(entitlements)
end

local default = Entitlements.new(game.GameId)
Entitlements.has = default.has
Entitlements.load = default.load
Entitlements.grant = default.grant
Entitlements.forget = default.forget
Entitlements.passKey = default.passKey
Entitlements.owned = default.owned
Entitlements.onChange = default.onChange

return table.freeze(Entitlements)

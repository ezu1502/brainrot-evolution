--!strict
--[[
	Playing with friends (Phase 10, spec section 19): each friend of a player
	in the same server adds Balance.friends.perFriend to their Power
	(Stats.friendsFactorOf). Only friends playing here count, never the whole
	friends list. Session only: nothing is saved.

	  joined(player)        asks Roblox whether the player is a friend of each
	                        one already here (each pair asked once, cached),
	                        then counts again for everyone
	  left(player)          forgets the player's pairs and counts again
	  friendsOf(player) -> number   the friends here now (what the click
	                        features use); a tester's TestFriends replaces it
	  setTest(player, count?)       (test tools) pretend friends; nil: real

	The count is published on each player (setCount: the attribute
	FriendsHere) for the client's prediction and the HUD.

	Dependencies are injected so tests can run it without Roblox services:
	  players      () -> { Player }
	  isFriends    (a, b) -> boolean?   may yield; nil: Roblox did not answer
	               (counted as not friends, asked again when someone joins)
	  setCount     (player, count) -> ()
	  onPlayerJoined / onPlayerLeft (callback(player))
]]

export type Dependencies = {
	read players: () -> { Player },
	read isFriends: (a: Player, b: Player) -> boolean?,
	read setCount: (player: Player, count: number) -> (),
	read onPlayerJoined: (callback: (player: Player) -> ()) -> (),
	read onPlayerLeft: (callback: (player: Player) -> ()) -> (),
}

local Friends = {}

function Friends.new(dependencies: Dependencies)
	-- By player: the players here who are their friends.
	local pairs_: { [Player]: { [Player]: boolean } } = {}
	local counts: { [Player]: number } = {}
	local tests: { [Player]: number } = {}
	local present: { [Player]: boolean } = {}

	local feature = {}

	local function recount()
		for _, player in dependencies.players() do
			local count = tests[player]
			if count == nil then
				count = 0
				for other in pairs_[player] or {} do
					if present[other] and other ~= player then
						count += 1
					end
				end
			end
			if counts[player] ~= count then
				counts[player] = count
				dependencies.setCount(player, count)
			end
		end
	end

	local function link(a: Player, b: Player)
		pairs_[a] = pairs_[a] or {}
		pairs_[b] = pairs_[b] or {}
		pairs_[a][b] = true
		pairs_[b][a] = true
	end

	function feature.joined(player: Player)
		present[player] = true
		pairs_[player] = pairs_[player] or {}
		for _, other in dependencies.players() do
			if other ~= player and present[other] and not (pairs_[player] :: any)[other] then
				if dependencies.isFriends(player, other) == true then
					link(player, other)
				end
			end
		end
		-- The player may have left while Roblox answered.
		if not present[player] then
			return
		end
		recount()
	end

	function feature.left(player: Player)
		present[player] = nil
		for _, others in pairs_ do
			others[player] = nil
		end
		pairs_[player] = nil
		counts[player] = nil
		tests[player] = nil
		recount()
	end

	function feature.friendsOf(player: Player): number
		return tests[player] or counts[player] or 0
	end

	function feature.setTest(player: Player, count: number?)
		tests[player] = count
		counts[player] = nil -- published again by the recount
		recount()
	end

	function feature.init()
		dependencies.onPlayerJoined(feature.joined)
		dependencies.onPlayerLeft(feature.left)
	end

	return table.freeze(feature)
end

return table.freeze(Friends)

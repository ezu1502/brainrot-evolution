-- Tests for playing with friends (Phase 10, step 3): the multiplier
-- (Shared.rules.Stats), the count on the server (Server.features.Friends),
-- the click with friends (Server.features.Click), the test tool and the HUD
-- pill.
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local shared = game:GetService("ReplicatedStorage").Shared
	local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
	local Friends = require(server.features.Friends)
	local Click = require(server.features.Click)
	local TestTools = require(server.features.TestTools)
	local Schema = require(server.platform.PlayerData.Schema)
	local BigNum = require(shared.core.BigNum)
	local Balance = require(shared.config.Balance)
	local Labels = require(shared.content.Labels)
	local Stats = require(shared.rules.Stats)
	local expect = t.expect

	local PER = Balance.friends.perFriend

	t.test("each friend adds perFriend to the Power, added not compounded (spec 19)", function()
		expect.equal(Stats.friendsFactorOf(nil), 1)
		expect.equal(Stats.friendsFactorOf(0), 1)
		expect.equal(Stats.friendsFactorOf(1), 1 + PER)
		expect.equal(Stats.friendsFactorOf(5), 1 + 5 * PER)
		expect.equal(Stats.friendsFactorOf(-3), 1)
		expect.equal(Stats.friendsFactorOf(0 / 0), 1)
		local data = Schema.default(1)
		local alone = Stats.clickMultiplier(data)
		expect.truthy(BigNum.eq(Stats.clickMultiplier(data, nil, 5), BigNum.mul(alone, BigNum.fromNumber(1 + 5 * PER))))
	end)

	local function players(...)
		return { ... }
	end

	local function setup(friendships)
		local env = { here = {}, counts = {}, asked = 0 }
		env.feature = Friends.new({
			players = function()
				return env.here
			end,
			isFriends = function(a, b)
				env.asked += 1
				local key = if a.Name < b.Name then `{a.Name}-{b.Name}` else `{b.Name}-{a.Name}`
				return friendships[key]
			end,
			setCount = function(player, count)
				env.counts[player] = count
			end,
			onPlayerJoined = function(callback)
				env.join = callback
			end,
			onPlayerLeft = function(callback)
				env.leave = callback
			end,
		})
		env.feature.init()
		env.enter = function(player)
			table.insert(env.here, player)
			env.join(player)
		end
		env.exit = function(player)
			table.remove(env.here, table.find(env.here, player) :: number)
			env.leave(player)
		end
		return env
	end

	t.test("only friends playing in the same server count; leaving takes them off", function()
		local A, B, C, D = { Name = "A" }, { Name = "B" }, { Name = "C" }, { Name = "D" }
		local env = setup({ ["A-B"] = true, ["A-C"] = true, ["B-C"] = false })
		env.enter(A)
		expect.equal(env.feature.friendsOf(A :: any), 0)
		env.enter(B)
		env.enter(C)
		env.enter(D)
		expect.equal(env.feature.friendsOf(A :: any), 2)
		expect.equal(env.feature.friendsOf(B :: any), 1)
		expect.equal(env.feature.friendsOf(D :: any), 0)
		expect.equal(env.counts[A], 2)
		env.exit(C)
		expect.equal(env.feature.friendsOf(A :: any), 1)
		expect.equal(env.counts[A], 1)
		local _ = players
	end)

	t.test("no answer from Roblox counts as not friends; pretend friends replace the count", function()
		local A, B = { Name = "A" }, { Name = "B" }
		local env = setup({}) -- every answer nil
		env.enter(A)
		env.enter(B)
		expect.equal(env.feature.friendsOf(A :: any), 0)
		env.feature.setTest(A :: any, 3)
		expect.equal(env.feature.friendsOf(A :: any), 3)
		expect.equal(env.counts[A], 3)
		env.feature.setTest(A :: any, nil)
		expect.equal(env.feature.friendsOf(A :: any), 0)
		expect.equal(env.counts[A], 0)
	end)

	t.test("a click counts the friends here", function()
		local data = Schema.default(1)
		local feature = Click.new({
			net = { on = function() end },
			playerData = {
				update = function(_player, mutator)
					mutator(data)
					return true
				end,
			},
			friendsOf = function()
				return 5
			end,
		})
		local expected = Stats.clicksGain(Schema.default(1), 1, nil, nil, 5)
		feature.click({} :: any)
		expect.truthy(BigNum.eq(Stats.powerOf(data), expected))
		expect.truthy(BigNum.gt(expected, Stats.clicksGain(Schema.default(1), 1)))
	end)

	t.test("TestFriends: test experience only, freezes the session, nil gives the real ones back", function()
		local set = {}
		local frozen = false
		local function tools(allowed)
			return TestTools.new({
				playerData = {
					update = function()
						return true
					end,
					freeze = function()
						frozen = true
						return true
					end,
				},
				entitlements = {
					has = function()
						return allowed
					end,
				},
				onPlayer = function() end,
				log = function() end,
				setFriends = function(_player, count)
					table.insert(set, tostring(count))
				end,
			})
		end
		local inside = tools(true)
		expect.truthy(inside.setFriends({} :: any, 3))
		expect.truthy(frozen)
		expect.falsy(inside.setFriends({} :: any, -1))
		expect.falsy(inside.setFriends({} :: any, "two"))
		expect.truthy(inside.setFriends({} :: any, nil))
		expect.falsy(tools(false).setFriends({} :: any, 2))
		expect.equal(table.concat(set, ","), "3,nil")
	end)

	t.test("the HUD pill shows the friends' multiplier after the potions, hidden at 0", function()
		local PotionHud = require(client.ui.PotionHud)
		local holder = Instance.new("ScreenGui")
		local rowFrame = Instance.new("Frame")
		rowFrame.Parent = holder
		local toastFrame = Instance.new("Frame")
		toastFrame.Parent = holder
		PotionHud.build(rowFrame, toastFrame)
		PotionHud.setFriends(2)
		expect.equal(PotionHud.texts().pills, `friends x{1 + 2 * PER} {Labels.friends.pill}`)
		PotionHud.render({}) -- the potions redraw: the pill stays
		expect.equal(PotionHud.texts().pills, `friends x{1 + 2 * PER} {Labels.friends.pill}`)
		PotionHud.setFriends(0)
		expect.equal(PotionHud.texts().pills, "")
		holder:Destroy()
	end)
end

-- Tests for the walking speed from the Movement Speed Upgrade
-- (Server.features.Walking).
return function(t)
	local Walking = require(game:GetService("ServerScriptService").Server.features.Walking)
	local Schema = require(game:GetService("ServerScriptService").Server.platform.PlayerData.Schema)
	local shared = game:GetService("ReplicatedStorage").Shared
	local Stats = require(shared.rules.Stats)
	local Upgrades = require(shared.rules.Upgrades)
	local expect = t.expect

	local A, B = { Name = "A" }, { Name = "B" }

	local function setup()
		local env = { data = { [A] = Schema.default(1) }, speed = {} }
		env.feature = Walking.new({
			players = function()
				return { A, B } :: any
			end,
			playerData = {
				get = function(player)
					return env.data[player]
				end,
			},
			setSpeed = function(player, speed)
				env.speed[player] = speed
			end,
			onHeartbeat = function(callback)
				env.heartbeat = callback
			end,
		})
		env.feature.init()
		return env
	end

	t.test("every player gets the speed of their Upgrade; no data, no change", function()
		local env = setup()
		env.feature.apply()
		expect.equal(env.speed[A], Upgrades.default.valueAt("moveSpeed", 0))
		expect.equal(env.speed[B], nil)
	end)

	t.test("a level bought shows up within a moment", function()
		local env = setup()
		env.heartbeat(Walking.EVERY)
		Stats.setUpgradeLevel(env.data[A], "moveSpeed", 2)
		env.heartbeat(Walking.EVERY / 2)
		expect.equal(env.speed[A], Upgrades.default.valueAt("moveSpeed", 0))
		env.heartbeat(Walking.EVERY / 2)
		expect.equal(env.speed[A], Upgrades.default.valueAt("moveSpeed", 2))
	end)
end

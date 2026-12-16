-- Tests for TELEPORT: the destination rules (Shared.rules.Destinations), the
-- server feature (Server.features.Teleporting, with a pretend world) and
-- the panel (ui/TeleportPanel, built off screen).
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local shared = game:GetService("ReplicatedStorage").Shared
	local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
	local Destinations = require(shared.rules.Destinations)
	local Journey = require(shared.rules.Journey)
	local Stats = require(shared.rules.Stats)
	local Teleporting = require(server.features.Teleporting)
	local Schema = require(server.platform.PlayerData.Schema)
	local expect = t.expect

	-- Rules -------------------------------------------------------------------

	t.test("ids name a kind in a world with an index", function()
		expect.equal(Destinations.id("World1", "stage", 3), "World1:stage:3")
		local parsed = Destinations.parse("World1:stage:3")
		expect.truthy(parsed ~= nil)
		expect.equal(parsed and parsed.world, "World1")
		expect.equal(parsed and parsed.kind, "stage")
		expect.equal(parsed and parsed.index, 3)
		for _, bad in { "World1:castle:3", "World1:stage", "World1:stage:-1", "stage:3", "", 3, string.rep("a", 70) } do
			expect.equal(Destinations.parse(bad), nil)
		end
		expect.equal(table.concat(Destinations.kinds(), ","), "stage")
	end)

	t.test("a Stage is open when it comes before the last one cleared", function()
		local function open(stage, highest)
			return Destinations.isOpen(Destinations.parse(Destinations.id("World1", "stage", stage)) :: any, highest)
		end
		expect.truthy(open(1, 2))
		expect.falsy(open(2, 2))
		expect.truthy(open(29, 30))
		expect.falsy(open(30, 30))
		expect.falsy(open(31, 30))
		expect.falsy(open(1, 1))
		expect.falsy(open(1, 0))
	end)

	t.test("a run can start at a teleported Stage", function()
		local journey = Journey.new()
		journey.startAt(5)
		expect.truthy(journey.active())
		expect.truthy(journey.canEnter(5))
		expect.falsy(journey.canEnter(6))
		expect.falsy(journey.canEnter(1)) -- not cleared in this run
		journey.clear(5)
		expect.truthy(journey.canEnter(6))
		expect.throws(function()
			journey.startAt(2)
		end)
	end)

	-- Server ------------------------------------------------------------------

	local PLAYER = { Name = "Tester" }

	local function room(index, world)
		return table.freeze({
			index = index,
			volume = CFrame.new(0, 12, -100 * index),
			size = Vector3.new(72, 24, 72),
			spawns = {},
			world = world or "World1",
			arrival = Vector3.new(0, 3, -100 * index + 30),
		})
	end

	local function setup(highest)
		local env = {
			data = Schema.default(1),
			inRun = false,
			dead = false,
			begun = nil,
			moved = nil,
			sent = {},
		}
		Stats.setHighestStageCleared(env.data, highest or 6)
		env.feature = Teleporting.new({
			net = {
				on = function(name, handler)
					env.handler = { name = name, run = handler }
				end,
				send = function(name, player, payload)
					table.insert(env.sent, { name = name, player = player, payload = payload })
				end,
			},
			playerData = {
				get = function()
					return env.data
				end,
			},
			rooms = function()
				return { [1] = room(1), [2] = room(2), [5] = room(5), [6] = room(6) }
			end,
			fighting = {
				inJourney = function()
					return env.inRun
				end,
				isDead = function()
					return env.dead
				end,
				beginAt = function(_player, stage)
					env.begun = stage
					return true
				end,
			},
			moveTo = function(_player, position)
				env.moved = position
			end,
			onPlayer = function(callback)
				callback(PLAYER)
			end,
		})
		env.feature.init()
		return env
	end

	t.test("teleports to an open Stage: a run starts there, at the Arrival", function()
		local env = setup(6)
		expect.truthy(env.feature.teleport(PLAYER :: any, "World1:stage:5"))
		expect.equal(env.begun, 5)
		expect.equal(env.moved, Vector3.new(0, 3, -470) + Vector3.new(0, 3, 0))
	end)

	t.test("refuses a Stage not open, missing from the map or in another world", function()
		local env = setup(6)
		expect.falsy(env.feature.teleport(PLAYER :: any, "World1:stage:6")) -- the last cleared
		expect.falsy(env.feature.teleport(PLAYER :: any, "World1:stage:3")) -- not in the map
		expect.falsy(env.feature.teleport(PLAYER :: any, "World2:stage:1"))
		expect.falsy(env.feature.teleport(PLAYER :: any, "nonsense"))
		expect.equal(env.begun, nil)
		expect.equal(env.moved, nil)
	end)

	t.test("refuses on a run or while dead", function()
		local env = setup(6)
		env.inRun = true
		expect.falsy(env.feature.teleport(PLAYER :: any, "World1:stage:1"))
		env.inRun = false
		env.dead = true
		expect.falsy(env.feature.teleport(PLAYER :: any, "World1:stage:1"))
		expect.equal(env.moved, nil)
	end)

	t.test("each player gets the catalog of the map on joining", function()
		local env = setup(6)
		local catalog = env.sent[1]
		expect.equal(catalog.name, "TeleportCatalog")
		local worlds = catalog.payload.worlds
		expect.equal(#worlds, 1)
		expect.equal(worlds[1].id, "World1")
		local ids = {}
		for _, entry in worlds[1].destinations do
			table.insert(ids, entry.id)
		end
		expect.equal(table.concat(ids, ","), "World1:stage:1,World1:stage:2,World1:stage:5,World1:stage:6")
	end)

	t.test("Skip Stage: to the next Stage not yet unlocked, taking one credit (Phase 9)", function()
		local env = setup(0) -- nothing cleared: next to clear is 1, so it skips to 2
		expect.equal(env.feature.skipTarget(PLAYER :: any), 2)
		local credits, refunds = 1, 0
		local function use()
			if credits > 0 then
				credits -= 1
				return true
			end
			return false
		end
		local function refund()
			refunds += 1
		end
		expect.truthy(env.feature.skip(PLAYER :: any, use, refund))
		expect.equal(env.begun, 2)
		expect.equal(credits, 0)
		expect.falsy(env.feature.skip(PLAYER :: any, use, refund)) -- no credit left
		env.inRun = true
		credits = 1
		expect.equal(env.feature.skipTarget(PLAYER :: any), nil) -- not on a run
		expect.falsy(env.feature.skip(PLAYER :: any, use, refund))
		expect.equal(credits, 1) -- kept
		env.inRun = false
		local last = setup(4) -- Stage 6 exists: 4 + 2
		expect.equal(last.feature.skipTarget(PLAYER :: any), 6)
		expect.equal(setup(6).feature.skipTarget(PLAYER :: any), nil) -- no Stage 8 in the map
		expect.equal(refunds, 0)
	end)

	t.test("the Teleport remote goes to the feature", function()
		local env = setup(6)
		expect.equal(env.handler.name, "Teleport")
		env.handler.run(PLAYER, "World1:stage:2")
		expect.equal(env.begun, 2)
	end)

	-- Panel -------------------------------------------------------------------

	t.test("the panel greys out what is not open, by world", function()
		local TeleportPanel = require(client.ui.TeleportPanel)
		local panel = TeleportPanel.build()
		local list = {}
		for stage = 1, 10 do
			table.insert(list, { id = Destinations.id("World1", "stage", stage), kind = "stage", index = stage })
		end
		TeleportPanel.setCatalog({ worlds = { { id = "World1", destinations = list } } })
		TeleportPanel.render(6)
		local tiles = TeleportPanel.tiles()
		for stage = 1, 10 do
			expect.equal(tiles[`World1:stage:{stage}`], stage < 6)
		end
		expect.equal((panel:FindFirstChild("RuleText", true) :: TextLabel).Text, "Teleport to any Stage before the last one you cleared (Stage 6).")
		local ten = panel:FindFirstChild("World1:stage:10", true) :: TextButton
		expect.truthy(ten:FindFirstChild("Boss") ~= nil)
		expect.equal((panel:FindFirstChild("World1", true) :: TextButton) ~= nil, true)
		TeleportPanel.render(1)
		expect.equal((panel:FindFirstChild("RuleText", true) :: TextLabel).Text, "Clear Stage 2 to unlock teleports.")
		-- Skip Stage (Phase 9): hidden until there is one, then its text.
		expect.equal(TeleportPanel.skipText(), nil)
		TeleportPanel.setSkip("Skip to Stage 8", "R$ 35")
		expect.equal(TeleportPanel.skipText(), "Skip to Stage 8 R$ 35")
		TeleportPanel.setSkip(nil)
		expect.equal(TeleportPanel.skipText(), nil)
		-- After the real worlds, the ones still to come (user, 2026-12-15).
		local Labels = require(game:GetService("ReplicatedStorage").Shared.content.Labels)
		local tabs = TeleportPanel.tabs()
		expect.equal(tabs[1], Labels.teleport.worlds.World1)
		expect.equal(tabs[2], Labels.teleport.soon[1])
		panel:Destroy()
	end)

	t.test("picking an open tile asks for it; a locked one does nothing", function()
		local TeleportPanel = require(client.ui.TeleportPanel)
		local panel = TeleportPanel.build()
		TeleportPanel.setCatalog({
			worlds = { { id = "World1", destinations = {
				{ id = "World1:stage:1", kind = "stage", index = 1 },
				{ id = "World1:stage:2", kind = "stage", index = 2 },
			} } },
		})
		TeleportPanel.render(2)
		local picked = {}
		TeleportPanel.onChoose(function(id)
			table.insert(picked, id)
		end)
		-- Activated cannot be fired from a test: pick runs the same path.
		TeleportPanel.pick("World1:stage:2")
		expect.equal(#picked, 0)
		TeleportPanel.pick("World1:stage:1")
		expect.equal(table.concat(picked, ","), "World1:stage:1")
		panel:Destroy()
	end)
end

-- Tests for buying and equipping Brainrots on the server
-- (Server.features.Brainrotting) and the podiums of the map
-- (Server.platform.WorldBrainrots), with a pretend world and data.
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local shared = game:GetService("ReplicatedStorage").Shared
	local Brainrotting = require(server.features.Brainrotting)
	local WorldBrainrots = require(server.platform.WorldBrainrots)
	local Schema = require(server.platform.PlayerData.Schema)
	local BigNum = require(shared.core.BigNum)
	local Brainrots = require(shared.rules.Brainrots)
	local Stats = require(shared.rules.Stats)
	local expect = t.expect

	local N = BigNum.fromNumber
	local PLAYER = { Name = "Tester" }
	local rules = Brainrots.default

	-- Podium N stands at (N * 20, 0, 0).
	local function spot(index)
		return Vector3.new(index * 20, 0, 0)
	end

	local function setup(trophies)
		local env = { data = Schema.default(1), ready = true, sent = {}, position = spot(1), sections = {} }
		Stats.setTrophies(env.data, trophies or BigNum.ZERO)
		env.feature = Brainrotting.new({
			net = {
				send = function(name, player, payload)
					table.insert(env.sent, { name = name, player = player, payload = payload })
				end,
			},
			playerData = {
				get = function()
					return if env.ready then env.data else nil
				end,
				update = function(_player, mutator, sections)
					if not env.ready then
						return false
					end
					table.insert(env.sections, sections)
					local draft = table.clone(env.data)
					draft.stats = table.clone(env.data.stats)
					draft.stats.brainrots = {
						owned = table.clone(env.data.stats.brainrots.owned),
						equipped = env.data.stats.brainrots.equipped,
					}
					mutator(draft)
					env.data = draft
					return true
				end,
			},
			positionOf = function()
				return env.position
			end,
			podiumAt = function(index)
				return if rules.idAt(index) then spot(index) else nil
			end,
			players = function()
				return { PLAYER } :: any
			end,
			setColor = function(_player, color)
				env.color = color
			end,
			onHeartbeat = function(callback)
				env.heartbeat = callback
			end,
		})
		env.feature.init()
		return env
	end

	local function id(index)
		return rules.idAt(index) :: string
	end

	t.test("buying takes the price, owns and equips it, and tells the client", function()
		local env = setup(BigNum.add(rules.priceOf(id(1)), N(7)))
		expect.truthy(env.feature.buy(PLAYER :: any, 1))
		expect.truthy(Stats.ownsBrainrot(env.data, id(1)))
		expect.equal(Stats.equippedBrainrotOf(env.data), id(1))
		expect.truthy(BigNum.eq(Stats.trophiesOf(env.data), N(7)))
		expect.equal(#env.sent, 1)
		expect.equal(env.sent[1].name, "BrainrotUnlocked")
		expect.equal(env.sent[1].payload.id, id(1))
		-- Only the stats section is touched.
		expect.equal(table.concat(env.sections[1], ","), "stats")
	end)

	t.test("not enough Trophies: nothing changes", function()
		local env = setup(BigNum.sub(rules.priceOf(id(1)), N(1)))
		expect.falsy(env.feature.buy(PLAYER :: any, 1))
		expect.falsy(Stats.ownsBrainrot(env.data, id(1)))
		expect.equal(#env.sent, 0)
	end)

	t.test("a Brainrot can be skipped", function()
		local env = setup(rules.priceOf(id(3)))
		env.position = spot(3)
		expect.truthy(env.feature.buy(PLAYER :: any, 3))
		expect.falsy(Stats.ownsBrainrot(env.data, id(1)))
		expect.equal(Stats.equippedBrainrotOf(env.data), id(3))
	end)

	t.test("one already owned cannot be bought again", function()
		local env = setup(BigNum.mul(rules.priceOf(id(1)), N(3)))
		expect.truthy(env.feature.buy(PLAYER :: any, 1))
		local left = Stats.trophiesOf(env.data)
		expect.falsy(env.feature.buy(PLAYER :: any, 1))
		expect.truthy(BigNum.eq(Stats.trophiesOf(env.data), left))
	end)

	t.test("far from the podium, or a podium with no Brainrot: refused", function()
		local env = setup(BigNum.new(1, 30))
		env.position = spot(1) + Vector3.new(0, 0, Brainrotting.REACH + 1)
		expect.falsy(env.feature.buy(PLAYER :: any, 1))
		env.position = spot(1)
		expect.falsy(env.feature.buy(PLAYER :: any, 2)) -- standing at podium 1
		expect.falsy(env.feature.buy(PLAYER :: any, rules.count() + 1))
		expect.falsy(env.feature.buy(PLAYER :: any, "1" :: any))
		env.position = nil
		expect.falsy(env.feature.buy(PLAYER :: any, 1))
		expect.equal(next(env.data.stats.brainrots.owned), nil)
	end)

	t.test("refused while the data cannot change", function()
		local env = setup(BigNum.new(1, 30))
		env.ready = false
		expect.falsy(env.feature.buy(PLAYER :: any, 1))
		env.ready = true
		expect.falsy(Stats.ownsBrainrot(env.data, id(1)))
	end)

	t.test("equipping: only one owned, near its podium, not already equipped", function()
		local env = setup(BigNum.new(1, 30))
		expect.falsy(env.feature.equip(PLAYER :: any, 1)) -- not owned
		env.feature.buy(PLAYER :: any, 1)
		env.position = spot(2)
		env.feature.buy(PLAYER :: any, 2) -- now 2 is equipped
		expect.falsy(env.feature.equip(PLAYER :: any, 2)) -- already
		expect.falsy(env.feature.equip(PLAYER :: any, 1)) -- far from podium 1
		env.position = spot(1)
		expect.truthy(env.feature.equip(PLAYER :: any, 1))
		expect.equal(Stats.equippedBrainrotOf(env.data), id(1))
	end)

	t.test("the client shows Buy, Equip or no button, by its own data", function()
		local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
		local ClientBrainrotting = require(client.features.Brainrotting)
		local data = Schema.default(1)
		expect.equal(ClientBrainrotting.buttonFor(data, id(1)), "buy")
		Stats.addBrainrot(data, id(1))
		Stats.addBrainrot(data, id(2))
		Stats.equipBrainrot(data, id(2))
		expect.equal(ClientBrainrotting.buttonFor(data, id(1)), "equip")
		expect.equal(ClientBrainrotting.buttonFor(data, id(2)), nil)
		expect.equal(ClientBrainrotting.nameOf(id(1)), require(shared.content.Labels).brainrots.names[id(1)])
		expect.equal(ClientBrainrotting.nameOf("jetpack"), "jetpack")
	end)

	t.test("the body wears the colour of the Brainrot equipped; none leaves it", function()
		local BrainrotLooks = require(shared.content.BrainrotLooks)
		local env = setup(BigNum.new(1, 30))
		env.heartbeat(Brainrotting.LOOK_EVERY)
		expect.equal(env.color, nil)
		env.feature.buy(PLAYER :: any, 1)
		env.heartbeat(Brainrotting.LOOK_EVERY / 2)
		expect.equal(env.color, nil) -- not yet
		env.heartbeat(Brainrotting.LOOK_EVERY / 2)
		expect.equal(env.color, BrainrotLooks.colors[id(1)])
	end)

	t.test("the client's podium state: equipped, owned, buy or poor", function()
		local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
		local ClientBrainrotting = require(client.features.Brainrotting)
		local data = Schema.default(1)
		expect.equal(ClientBrainrotting.stateOf(data, id(1)), "poor")
		Stats.setTrophies(data, rules.priceOf(id(1)))
		expect.equal(ClientBrainrotting.stateOf(data, id(1)), "buy")
		Stats.addBrainrot(data, id(1))
		Stats.addBrainrot(data, id(2))
		Stats.equipBrainrot(data, id(2))
		expect.equal(ClientBrainrotting.stateOf(data, id(1)), "owned")
		expect.equal(ClientBrainrotting.stateOf(data, id(2)), "equipped")
	end)

	-- Podiums of the map --------------------------------------------------------

	local function podium(root, index, withPrompt)
		local model = Instance.new("Model")
		model.Name = `Podium{index}`
		model:SetAttribute("Index", index)
		model:AddTag("BrainrotPodium")
		if withPrompt then
			local part = Instance.new("Part")
			part.Name = "Prompt"
			part.Parent = model
		end
		model.Parent = root
		return model
	end

	t.test("podiums are read in order; problems are found", function()
		local root = Instance.new("Folder")
		root.Parent = game:GetService("ServerStorage")
		podium(root, 2, true)
		podium(root, 1, true)
		local list = WorldBrainrots.podiums(root)
		expect.equal(#list, 2)
		expect.equal(list[1].index, 1)
		expect.equal(#WorldBrainrots.problems(2, root), 0)
		podium(root, 2, true) -- twice
		podium(root, 9, false) -- out of the table and no Prompt
		expect.equal(#WorldBrainrots.problems(2, root), 3)
		root:Destroy()
	end)

	t.test("each podium gets a hold-to-buy and a tap-to-equip E button", function()
		local root = Instance.new("Folder")
		root.Parent = game:GetService("ServerStorage")
		local model = podium(root, 1, true)
		WorldBrainrots.attach(function() end, function() end, root)
		local buy = model:FindFirstChild("BuyPrompt", true) :: ProximityPrompt
		local equip = model:FindFirstChild("EquipPrompt", true) :: ProximityPrompt
		expect.truthy(buy ~= nil and equip ~= nil)
		expect.equal(buy.HoldDuration, WorldBrainrots.HOLD)
		expect.equal(equip.HoldDuration, 0)
		expect.equal(buy.KeyboardKeyCode, Enum.KeyCode.E)
		expect.equal(buy.ActionText, "Hold to Buy")
		root:Destroy()
	end)
end

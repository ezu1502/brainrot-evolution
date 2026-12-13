-- Tests for the trail screens (Phase 7, step 6b): what they show (client
-- state/TrailsView), the panel built off screen, the banner and the ribbon.
return function(t)
	local server = game:GetService("ServerScriptService").Server
	local shared = game:GetService("ReplicatedStorage").Shared
	local client = game:GetService("StarterPlayer").StarterPlayerScripts.Client
	local Schema = require(server.platform.PlayerData.Schema)
	local BigNum = require(shared.core.BigNum)
	local Labels = require(shared.content.Labels)
	local Trails = require(shared.rules.Trails)
	local Stats = require(shared.rules.Stats)
	local TrailsView = require(client.state.TrailsView)
	local expect = t.expect

	local rules = Trails.default
	local ladder, special = {}, nil
	for _, id in rules.list() do
		if rules.forSale(id) then
			table.insert(ladder, id)
		else
			special = special or id
		end
	end

	t.test("every trail has a shown name", function()
		for _, id in rules.list() do
			expect.truthy((Labels.trails.names :: any)[id] ~= nil)
		end
	end)

	t.test("the ladder by world; the special one only once owned", function()
		local data = Schema.default(1)
		local screen = TrailsView.screen(data, "ready")
		expect.equal(#screen.groups, 1)
		expect.equal(screen.groups[1].world, 1)
		expect.equal(#screen.groups[1].cards, #ladder)
		expect.equal(screen.groups[1].cards[1].id, ladder[1])
		expect.equal(screen.worn, nil)
		Stats.addTrail(data, special)
		Stats.equipTrail(data, special)
		screen = TrailsView.screen(data, "ready")
		expect.equal(#screen.groups, 2)
		expect.equal(screen.groups[2].world, nil)
		expect.equal(screen.groups[2].cards[1].equipped, true)
		expect.equal((screen.worn :: any).id, special)
	end)

	t.test("a card can be paid only with the Trophies, the data ready and not owned", function()
		local data = Schema.default(1)
		Stats.setTrophies(data, rules.priceOf(ladder[1]))
		local cards = TrailsView.screen(data, "ready").groups[1].cards
		expect.truthy(cards[1].affordable)
		expect.falsy(cards[2].affordable)
		expect.falsy(TrailsView.screen(data, "paused").groups[1].cards[1].affordable)
		Stats.addTrail(data, ladder[1])
		local before = TrailsView.key(TrailsView.screen(data, "ready"))
		expect.falsy(TrailsView.screen(data, "ready").groups[1].cards[1].affordable) -- owned
		Stats.equipTrail(data, ladder[1])
		expect.truthy(TrailsView.key(TrailsView.screen(data, "ready")) ~= before)
	end)

	t.test("the panel draws BUY, EQUIP and EQUIPPED and reports presses", function()
		local TrailsPanel = require(client.ui.TrailsPanel)
		local window = TrailsPanel.build()
		local data = Schema.default(1)
		Stats.setTrophies(data, BigNum.new(1, 30))
		Stats.addTrail(data, ladder[1])
		Stats.addTrail(data, ladder[2])
		Stats.equipTrail(data, ladder[2])
		TrailsPanel.render(TrailsView.screen(data, "ready"))
		local texts = TrailsPanel.texts()
		expect.equal(texts.worn, TrailsView.nameOf(ladder[2]))
		local expected = { string.format(Labels.trails.world, 1) }
		for index, id in ladder do
			local caption = if index == 1 then Labels.trails.equip elseif index == 2 then Labels.trails.equipped else Labels.trails.buy
			table.insert(expected, `{TrailsView.nameOf(id)}={caption}`)
		end
		expect.equal(texts.rows, table.concat(expected, ","))
		local bought = {}
		TrailsPanel.on("buy", function(id)
			table.insert(bought, id)
		end)
		TrailsPanel.press("buy", ladder[3])
		expect.equal(bought[1], ladder[3])
		window:Destroy()
	end)

	t.test("the banner of a trail bought", function()
		local Banner = require(client.ui.Banner)
		local gui = Banner.build()
		Banner.trailUnlocked("Trail 1", 1.2, 1.05)
		local title, subtitle = Banner.texts()
		expect.equal(title, string.format(Labels.trails.unlocked, "Trail 1"))
		expect.equal(subtitle, string.format(Labels.trails.bonus, "1.2", "1.05"))
		gui:Destroy()
	end)

	t.test("the ribbon reads the published trail", function()
		local TrailVisuals = require(client.world.TrailVisuals)
		expect.equal(TrailVisuals.idOf(ladder[1]), ladder[1])
		expect.equal(TrailVisuals.idOf(""), nil)
		expect.equal(TrailVisuals.idOf(nil), nil)
		expect.equal(TrailVisuals.idOf("gone"), nil)
		local TrailsPanel = require(client.ui.TrailsPanel)
		expect.truthy(#TrailsPanel.colorsOf(special).Keypoints > 2) -- many colours
		expect.equal(#TrailsPanel.colorsOf(ladder[1]).Keypoints, 2)
	end)
end

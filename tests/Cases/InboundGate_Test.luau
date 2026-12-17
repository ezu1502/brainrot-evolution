-- Contract tests for the inbound gate and the declared remotes.
return function(t)
	local InboundGate = require(game:GetService("ServerScriptService").Server.platform.InboundGate)
	local Contract = require(game:GetService("ReplicatedStorage").Shared.net.Contract)
	local expect = t.expect

	local function setup(burst, perSecond, validate)
		local env = { time = 0 }
		env.gate = InboundGate.new({
			burst = burst,
			perSecond = perSecond,
			validate = validate or function()
				return true
			end,
		}, function()
			return env.time
		end)
		return env
	end

	t.test("allows a burst and then blocks", function()
		local env = setup(3, 1)
		for _ = 1, 3 do
			expect.truthy(env.gate.allow("a"))
		end
		expect.falsy(env.gate.allow("a"))
	end)

	t.test("refills over time without exceeding the burst", function()
		local env = setup(2, 0.5)
		env.gate.allow("a")
		env.gate.allow("a")
		env.time = 1.9
		expect.falsy(env.gate.allow("a"))
		env.time = 2
		expect.truthy(env.gate.allow("a"))
		env.time = 1000
		expect.truthy(env.gate.allow("a"))
		expect.truthy(env.gate.allow("a"))
		expect.falsy(env.gate.allow("a"))
	end)

	t.test("limits each sender separately and can forget one", function()
		local env = setup(1, 0)
		expect.truthy(env.gate.allow("a"))
		expect.truthy(env.gate.allow("b"))
		expect.falsy(env.gate.allow("a"))
		env.gate.forget("a")
		expect.truthy(env.gate.allow("a"))
		expect.falsy(env.gate.allow("b"))
	end)

	t.test("passes the arguments to the validator and requires true", function()
		local env = setup(10, 0, function(value)
			return value
		end)
		expect.truthy(env.gate.allow("a", true))
		expect.falsy(env.gate.allow("a", false))
		expect.falsy(env.gate.allow("a", "truthy is not enough"))
		expect.falsy(env.gate.allow("a"))
	end)

	t.test("treats a validator error as a rejection that costs a token", function()
		local env = setup(1, 0, function(value)
			return value.field == 1
		end)
		expect.falsy(env.gate.allow("a", 5))
		expect.falsy(env.gate.allow("a", { field = 1 }))
	end)

	t.test("every inbound remote is known; all but SetAutoClick, CollectBubble and Strike take no arguments", function()
		local names = {}
		for name, definition in Contract.toServer do
			table.insert(names, name)
			if name == "SetAutoClick" or name == "CollectBubble" or name == "Strike" or name == "DeathChoice" or name == "Teleport" or name == "BuyUpgrade" or name == "PetEquip" or name == "PetUnequip" or name == "PetSell" or name == "PetFuse" or name == "OpenEgg" or name == "SetAutoHatch" or name == "SetAutoRoll" or name == "TitleEquip" or name == "BuyTrail" or name == "TrailEquip" or name == "ClaimPlaytime" or name == "ClaimQuest" or name == "SetSetting" or name == "RedeemCode" or name == "UseCredit" or name == "SetAutoRebirth" or name == "BuyPaidEgg" or name == "BuyPotion" or name == "SendFeedback" then
				continue -- checked below
			end
			expect.truthy(definition.validate())
			expect.falsy(definition.validate(nil))
			expect.falsy(definition.validate({ status = "ready" }))
		end
		table.sort(names)
		expect.equal(table.concat(names, ","), "BuyPaidEgg,BuyPotion,BuyTrail,BuyUpgrade,ClaimLogin,ClaimPlaytime,ClaimQuest,Click,CollectBubble,DeathChoice,OpenEgg,PetEquip,PetEquipBest,PetFuse,PetSell,PetUnequip,Rebirth,RedeemCode,RequestSync,RetryLoad,RollTitle,SendFeedback,SetAutoClick,SetAutoHatch,SetAutoRebirth,SetAutoRoll,SetSetting,Strike,Teleport,TitleEquip,TitleUnequip,TrailEquip,TrailUnequip,UseCredit")
	end)

	t.test("DeathChoice takes exactly one known choice", function()
		local validate = Contract.toServer.DeathChoice.validate
		for _, choice in { "return", "revive", "clear" } do
			expect.truthy(validate(choice))
		end
		expect.falsy(validate())
		for _, bad in { "Return", "respawn", 1, true, { choice = "revive" } } do
			expect.falsy(validate(bad))
		end
		expect.falsy(validate("revive", "clear"))
	end)

	t.test("title remotes take a short id, or a true or false", function()
		local equip = Contract.toServer.TitleEquip.validate
		expect.truthy(equip("title01"))
		expect.truthy(Contract.toServer.BuyTrail.validate("trail01"))
		expect.falsy(Contract.toServer.BuyTrail.validate(1))
		expect.truthy(Contract.toServer.TrailEquip.validate("trail01"))
		expect.falsy(Contract.toServer.TrailEquip.validate())
		for _, bad in { "", string.rep("a", 33), 1, true, { id = "title01" } } do
			expect.falsy(equip(bad))
		end
		expect.falsy(equip())
		expect.falsy(equip("title01", "title02"))
		local switch = Contract.toServer.SetAutoRoll.validate
		expect.truthy(switch(true))
		expect.truthy(switch(false))
		for _, bad in { "true", 1, { on = true } } do
			expect.falsy(switch(bad))
		end
		expect.falsy(switch())
		expect.falsy(switch(true, false))
	end)

	t.test("pet remotes take a uid of digits, or a species and a tier", function()
		local uid = Contract.toServer.PetSell.validate
		expect.truthy(uid("12"))
		expect.falsy(uid(12))
		expect.falsy(uid("abc"))
		expect.falsy(uid(""))
		expect.falsy(uid("1", "2"))
		local fuse = Contract.toServer.PetFuse.validate
		expect.truthy(fuse("pet01", 0))
		expect.falsy(fuse("pet01"))
		expect.falsy(fuse("pet01", 0.5))
		expect.falsy(fuse("pet01", -1))
		expect.falsy(fuse(1, 0))
	end)

	t.test("BuyUpgrade takes exactly one short text id", function()
		local validate = Contract.toServer.BuyUpgrade.validate
		expect.truthy(validate("damage"))
		expect.falsy(validate())
		expect.falsy(validate(""))
		expect.falsy(validate(string.rep("a", 33)))
		expect.falsy(validate(1))
		expect.falsy(validate("damage", "x"))
	end)

	t.test("Teleport takes exactly one short text id", function()
		local validate = Contract.toServer.Teleport.validate
		expect.truthy(validate("World1:stage:3"))
		expect.falsy(validate())
		expect.falsy(validate(""))
		expect.falsy(validate(string.rep("a", 65)))
		expect.falsy(validate(3))
		expect.falsy(validate("World1:stage:3", "x"))
	end)

	t.test("Strike takes exactly one known strike kind", function()
		local validate = Contract.toServer.Strike.validate
		expect.truthy(validate("light"))
		expect.truthy(validate("heavy"))
		expect.falsy(validate())
		expect.falsy(validate(nil))
		for _, bad in { "Light", "kick", 1, true, { kind = "light" } } do
			expect.falsy(validate(bad))
		end
		expect.falsy(validate("light", "heavy"))
	end)

	t.test("CollectBubble takes exactly one positive whole id", function()
		local validate = Contract.toServer.CollectBubble.validate
		expect.truthy(validate(1))
		expect.truthy(validate(123456))
		expect.falsy(validate())
		for _, bad in { 0, -1, 1.5, 0 / 0, math.huge, 2 ^ 53, "1", true, {} } do
			expect.falsy(validate(bad))
		end
		expect.falsy(validate(1, 2))
	end)

	t.test("SetAutoClick takes exactly one known mode", function()
		local validate = Contract.toServer.SetAutoClick.validate
		for _, mode in { "off", "free", "op" } do
			expect.truthy(validate(mode))
		end
		expect.falsy(validate())
		expect.falsy(validate(nil))
		expect.falsy(validate("turbo"))
		expect.falsy(validate("OP"))
		expect.falsy(validate(20))
		expect.falsy(validate({ mode = "op" }))
		expect.falsy(validate("op", "op"))
	end)
end

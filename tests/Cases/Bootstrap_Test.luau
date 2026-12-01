-- Contract tests for ReplicatedStorage.Shared.core.Bootstrap.
return function(t)
	local Bootstrap = require(game:GetService("ReplicatedStorage").Shared.core.Bootstrap)
	local expect = t.expect

	local function recorder(log, name)
		return {
			name = name,
			module = {
				init = function()
					table.insert(log, name .. ".init")
				end,
				start = function()
					table.insert(log, name .. ".start")
				end,
			},
		}
	end

	t.test("initializes every module before starting any, in list order", function()
		local log = {}
		Bootstrap.run({ recorder(log, "a"), recorder(log, "b") })
		expect.equal(table.concat(log, " "), "a.init b.init a.start b.start")
	end)

	t.test("accepts an empty list", function()
		Bootstrap.run({})
	end)

	t.test("treats init and start as optional", function()
		local started = false
		Bootstrap.run({
			{ name = "none", module = {} },
			{
				name = "startOnly",
				module = {
					start = function()
						started = true
					end,
				},
			},
		})
		expect.truthy(started)
	end)

	t.test("a failing init stops the boot before anything starts", function()
		local log = {}
		local message = expect.throws(function()
			Bootstrap.run({
				recorder(log, "a"),
				{
					name = "Broken",
					module = {
						init = function()
							error("boom")
						end,
					},
				},
				recorder(log, "c"),
			})
		end)
		expect.truthy(string.find(message, "Broken.init failed", 1, true))
		expect.truthy(string.find(message, "boom", 1, true))
		expect.equal(table.concat(log, " "), "a.init")
	end)

	t.test("rejects a module that yields and does not resume it later", function()
		local resumed = false
		local message = expect.throws(function()
			Bootstrap.run({
				{
					name = "Slow",
					module = {
						start = function()
							task.wait(0.05)
							resumed = true
						end,
					},
				},
			})
		end)
		expect.truthy(string.find(message, "Slow.start must not yield", 1, true))
		task.wait(0.2)
		expect.falsy(resumed)
	end)
end

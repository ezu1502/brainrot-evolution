-- Discovers and runs the cases under ServerStorage.UnitTest.Cases.
-- A case module returns function(t), using t.test(name, fn) and t.expect.
-- Usage (server, during Play):
--   require(game.ServerStorage.UnitTest.RunUnitTest)(filter, timeout)
--     filter   optional: only case modules whose name contains it
--     timeout  optional: seconds per case (default 60; some cases simulate
--              hours of fake time one frame per step, so they take ~15 s)
local ServerStorage = game:GetService("ServerStorage")

local function fmt(value)
	if type(value) == "string" then
		return string.format("%q", value)
	end
	return tostring(value)
end

local expect = {}

function expect.equal(actual, expected)
	if actual ~= expected then
		error(string.format("expected %s, got %s", fmt(expected), fmt(actual)), 2)
	end
end

function expect.truthy(value)
	if not value then
		error(string.format("expected truthy, got %s", fmt(value)), 2)
	end
end

function expect.falsy(value)
	if value then
		error(string.format("expected falsy, got %s", fmt(value)), 2)
	end
end

function expect.near(actual, expected, tolerance)
	tolerance = tolerance or 1e-6
	if type(actual) ~= "number" or not (math.abs(actual - expected) <= tolerance) then
		error(string.format("expected %s within %s of %s", fmt(actual), fmt(tolerance), fmt(expected)), 2)
	end
end

-- Returns the error message so a case can also assert on it.
function expect.throws(fn)
	local ok, err = pcall(fn)
	if ok then
		error("expected the function to throw, but it returned normally", 2)
	end
	return tostring(err)
end

-- The timeout only bounds cases that yield.
local function runOne(fn, timeout)
	local done, ok, err = false, false, nil
	task.spawn(function()
		ok, err = pcall(fn)
		done = true
	end)
	local waited = 0
	while not done and waited < timeout do
		waited += task.wait()
	end
	if not done then
		return false, string.format("timeout after %.1fs", timeout)
	end
	return ok, tostring(err)
end

return function(filter, timeout)
	timeout = timeout or 60
	local totals = { run = 0, passed = 0, failed = 0, failures = {} }

	local function fail(label, message)
		totals.failed += 1
		local line = string.format("[FAIL] %s | %s", label, message)
		table.insert(totals.failures, line)
		warn(line)
	end

	local modules = ServerStorage.UnitTest.Cases:GetDescendants()
	table.sort(modules, function(a, b)
		return a.Name < b.Name
	end)

	for _, module in modules do
		if module:IsA("ModuleScript") and (filter == nil or string.find(module.Name, filter, 1, true)) then
			local loaded, caseFn = pcall(require, module)
			if not loaded or type(caseFn) ~= "function" then
				totals.run += 1
				fail(module.Name, "case module did not return a function: " .. tostring(caseFn))
				continue
			end

			local t = { expect = expect }
			function t.test(name, fn)
				totals.run += 1
				local ok, message = runOne(fn, timeout)
				if ok then
					totals.passed += 1
				else
					fail(module.Name .. " > " .. name, message)
				end
			end

			local built, buildError = pcall(caseFn, t)
			if not built then
				totals.run += 1
				fail(module.Name, "error while building cases: " .. tostring(buildError))
			end
		end
	end

	if totals.run == 0 then
		fail("runner", "no test cases found")
	end

	print(string.format("[SUMMARY] %d run, %d passed, %d failed", totals.run, totals.passed, totals.failed))
	return totals
end

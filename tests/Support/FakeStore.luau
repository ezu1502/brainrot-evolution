-- In-memory stand-in for GlobalDataStore:UpdateAsync with failure injection.
-- Values are copied in and out, like a real store.
local function deepCopy(value)
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, child in value do
		copy[key] = deepCopy(child)
	end
	return copy
end

return function()
	local fake = {
		records = {},
		userIds = {},
		requests = 0,
		writes = 0,
		-- Consumed one per request, in order:
		--   "fail"      raise without applying anything
		--   "ambiguous" apply the update, then raise
		script = {},
		down = false, -- every request fails while true
		gate = false, -- requests wait while true
		waiting = 0,
		-- Runs once between two runs of transform, simulating another server.
		interfere = nil,
	}

	function fake.failNext(count, mode)
		for _ = 1, count do
			table.insert(fake.script, mode or "fail")
		end
	end

	function fake.update(key, transform)
		fake.requests += 1
		local mode = table.remove(fake.script, 1) or "ok"
		if fake.gate then
			fake.waiting += 1
			while fake.gate do
				task.wait()
			end
			fake.waiting -= 1
		end
		if fake.down or mode == "fail" then
			error("injected failure")
		end

		local result, userIds = transform(deepCopy(fake.records[key]))
		if fake.interfere then
			local interfere = fake.interfere
			fake.interfere = nil
			interfere()
			result, userIds = transform(deepCopy(fake.records[key]))
		end

		if result ~= nil then
			fake.records[key] = deepCopy(result)
			fake.userIds[key] = userIds
			fake.writes += 1
		end
		if mode == "ambiguous" then
			error("injected failure after write")
		end
	end

	return fake
end

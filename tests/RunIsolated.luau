-- Runs the suite against the CURRENT source of every module, for Edit mode.
--
-- In Edit mode, require() keeps modules loaded between runs, so a plain run can
-- test code that has since changed. This loader compiles each module's Source
-- with a cache that lives for a single run. It creates no instances and the
-- game's scripts do not run.
--
-- Usage (Command Bar, without Play):
--   require(game.ServerStorage.UnitTest.RunIsolated)(filter, timeout)
--
-- Needs loadstring (Command Bar and plugins). Only this file is subject to
-- require's cache: reopen the place after changing it.
return function(filter, timeout)
	local loaded = {}

	local function isolatedRequire(moduleScript)
		local entry = loaded[moduleScript]
		if not entry then
			local chunk = assert(loadstring(moduleScript.Source, "=" .. moduleScript:GetFullName()))
			setfenv(chunk, setmetatable({ script = moduleScript, require = isolatedRequire }, { __index = getfenv() }))
			entry = { value = chunk() }
			loaded[moduleScript] = entry
		end
		return entry.value
	end

	return isolatedRequire(script.Parent.RunUnitTest)(filter, timeout)
end

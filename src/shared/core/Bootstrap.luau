--!strict
--[[
	Starts an explicit, ordered list of modules in two phases:
	  1. init  on every module: wiring only, such as registrations;
	  2. start on every module: connect events and begin work.

	So during start, every module may assume all others are initialized.
	Both functions are optional and must not yield (use task.spawn for
	long-running work). Any failure stops the boot with the module's name.
]]

export type Entry = {
	name: string,
	module: { [string]: any },
}

local Bootstrap = {}

local function runPhase(entries: { Entry }, phase: string)
	for _, entry in entries do
		local callback = entry.module[phase]
		if callback == nil then
			continue
		end

		local thread = coroutine.create(callback)
		local ok, message = coroutine.resume(thread)
		if not ok then
			error(`Bootstrap: {entry.name}.{phase} failed: {message}\n{debug.traceback(thread)}`, 0)
		end
		if coroutine.status(thread) ~= "dead" then
			task.cancel(thread)
			error(`Bootstrap: {entry.name}.{phase} must not yield`, 0)
		end
	end
end

function Bootstrap.run(entries: { Entry })
	runPhase(entries, "init")
	runPhase(entries, "start")
end

return table.freeze(Bootstrap)

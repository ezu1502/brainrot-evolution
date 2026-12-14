--!strict
--[[
	The game's sound effects all play through one group (Phase 8), so the
	SFX switch of the Settings panel turns them all off at once. Every new
	effect sound joins it (Sfx.group()). Music will get its own group.

	  Sfx.group() -> SoundGroup         made on first use, in SoundService
	  Sfx.setOn(on)                     the Settings switch
	  Sfx.isOn() -> boolean
]]

local SoundService = game:GetService("SoundService")

local Sfx = {}

local made: SoundGroup? = nil
local on = true

function Sfx.group(): SoundGroup
	local group = made
	if group == nil or group.Parent == nil then
		local fresh = Instance.new("SoundGroup")
		fresh.Name = "SFX"
		fresh.Volume = if on then 1 else 0
		fresh.Parent = SoundService
		made = fresh
		return fresh
	end
	return group
end

function Sfx.setOn(value: boolean)
	on = value
	Sfx.group().Volume = if value then 1 else 0
end

function Sfx.isOn(): boolean
	return on
end

return Sfx

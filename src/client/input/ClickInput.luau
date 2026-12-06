--!strict
--[[
	What counts as a click: a mouse click, a touch or the gamepad's right
	trigger, anywhere in the world. Input already used by the interface (a
	button, the chat, the DataGate screen) is ignored, so clicking a menu
	never counts as a click.
]]

local UserInputService = game:GetService("UserInputService")

local ClickInput = {}

local CLICK_INPUTS: { [Enum.UserInputType]: boolean } = {
	[Enum.UserInputType.MouseButton1] = true,
	[Enum.UserInputType.Touch] = true,
}

-- Calls onClick(screenPosition) for every world click.
function ClickInput.connect(onClick: (position: Vector2) -> ()): RBXScriptConnection
	return UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed then
			return
		end
		if CLICK_INPUTS[input.UserInputType] then
			onClick(Vector2.new(input.Position.X, input.Position.Y))
		elseif input.KeyCode == Enum.KeyCode.ButtonR2 then
			-- A gamepad has no pointer: the gain appears at the screen centre.
			local camera = workspace.CurrentCamera
			onClick(if camera then camera.ViewportSize / 2 else Vector2.zero)
		end
	end)
end

return table.freeze(ClickInput)

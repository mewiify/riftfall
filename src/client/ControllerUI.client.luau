--!strict
-- Controller support (plan task: controller). Every screen is made of buttons, so a controller
-- gets Roblox's gamepad cursor: the left stick moves it and A presses what it is over. B hides the
-- cursor; any other controller press, or a stick push, brings it back. See ControllerRules.luau.
-- The loading screen handles controller presses itself, so the cursor waits until it is gone.

local GamepadService = game:GetService("GamepadService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ControllerRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ControllerRules"))

local player = Players.LocalPlayer

local function loading(): boolean
	return player:GetAttribute("Loading") ~= nil
end

local function cursorOn(): boolean
	return GamepadService.GamepadCursorEnabled
end

local function wake()
	local ok, err = pcall(function()
		GamepadService:EnableGamepadCursor(nil)
	end)
	if not ok then
		warn("Controller cursor:", err)
	end
end

UserInputService.InputBegan:Connect(function(input: InputObject)
	if ControllerRules.wakes(input.UserInputType.Name, input.KeyCode.Name, cursorOn(), loading()) then
		wake()
	end
end)
UserInputService.InputChanged:Connect(function(input: InputObject)
	if input.KeyCode ~= Enum.KeyCode.Thumbstick1 or cursorOn() or loading() then
		return
	end
	if ControllerRules.isGamepad(input.UserInputType.Name) and ControllerRules.stickWakes(input.Position.X, input.Position.Y) then
		wake()
	end
end)

-- A player who joins holding a controller gets the cursor as soon as the loading screen is gone.
task.spawn(function()
	while loading() do
		player:GetAttributeChangedSignal("Loading"):Wait()
	end
	if UserInputService:GetLastInputType().Name:sub(1, 7) == "Gamepad" and not cursorOn() then
		wake()
	end
end)

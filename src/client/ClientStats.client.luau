--!strict
-- Every few minutes, tells the server this player's average FPS and device type, for the game's analytics
-- (AnalyticsService.server.luau). The server checks and buckets both, so nothing here is trusted.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local FIRST_AFTER = 60 -- seconds; loading frames would drag the first number down
local EVERY = 300

local found = ReplicatedStorage:WaitForChild("RiftfallRemotes"):WaitForChild("ClientStats", 60)
if not found then
	return
end
local remote = found :: RemoteEvent

local function device(): string
	if UserInputService.VREnabled then
		return "VR"
	elseif GuiService:IsTenFootInterface() then
		return "Console"
	elseif UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		local camera = workspace.CurrentCamera
		local size = if camera then camera.ViewportSize else Vector2.new(0, 0)
		return if math.min(size.X, size.Y) >= 600 then "Tablet" else "Phone"
	end
	return "Desktop"
end

local frames = 0
RunService.RenderStepped:Connect(function()
	frames += 1
end)

local pause = FIRST_AFTER
while true do
	frames = 0
	local started = os.clock()
	task.wait(pause)
	local seconds = os.clock() - started
	if seconds > 0 then
		remote:FireServer(frames / seconds, device())
	end
	pause = EVERY
end

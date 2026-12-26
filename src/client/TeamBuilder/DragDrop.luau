--!strict
-- Dragging heroes on the Units page, with a mouse or a finger. A press that does not move stays a
-- normal tap. In a list that scrolls, a finger picks a hero up by pulling sideways or by holding
-- still for a moment; swiping up or down scrolls as usual.

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local UIKit = require(script.Parent.Parent:WaitForChild("UIKit"))

local START = 8 -- pixels a press has to move before it counts as a drag
local HOLD = 0.3 -- seconds a finger rests on a hero in the list to pick it up
local WIDTH, HEIGHT = 129, 139 -- of a hero tile, in hub units

local DragDrop = {}

-- options:
--   gui = the screen, scale() = size of a hub unit in pixels, draw(parent, id) = draws a hero tile
--   aim(id, point, fromList) = what a drop there would do ({ label = text, ... }) or nil; called on every move.
--     fromList: the hero was picked up in the scrolling list
--   drop(id, target) = let go over a target, done() = the drag is over, shown() = the page is open
function DragDrop.new(options: any)
	local gui = options.gui :: ScreenGui
	local press: any = nil -- the press that may become a drag, or is one
	local dragged = false -- true until just after a drag ends, so letting go is not also a tap

	local function finish(target: any)
		local old = press
		press = nil
		if not old then
			return
		end
		if old.list then
			old.list.ScrollingEnabled = true
		end
		if not old.ghost then
			return
		end
		old.ghost:Destroy()
		task.delay(0.1, function()
			if not (press and press.ghost) then
				dragged = false
			end
		end)
		options.done()
		if target then
			options.drop(old.id, target)
		end
	end

	local function follow(point: Vector2)
		if not options.shown() then
			finish(nil)
			return
		end
		local at = point - gui.AbsolutePosition
		if press.touch then -- above the finger, so it stays visible
			at -= Vector2.new(0, HEIGHT * 0.75 * press.scale)
		end
		press.ghost.Position = UDim2.fromOffset(at.X, at.Y)
		press.target = options.aim(press.id, point, press.list ~= nil)
		press.caption.Text = if press.target then press.target.label else ""
	end

	local function start()
		dragged = true
		press.scale = options.scale()
		local ghost = UIKit.make("Frame", {
			Name = "DraggedHero",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(WIDTH, HEIGHT),
			BackgroundTransparency = 1,
			ZIndex = 60,
		})
		local grow = UIKit.make("UIScale", { Scale = press.scale * 0.8 })
		grow.Parent = ghost
		options.draw(ghost, press.id)
		local caption = UIKit.label({
			Name = "Caption",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 1, 6),
			Size = UDim2.fromOffset(260, 34),
			Text = "",
			TextColor3 = UIKit.COLORS.ready,
			MaxText = 100,
			ZIndex = 9,
		})
		caption.Parent = ghost
		ghost.Parent = gui
		TweenService:Create(grow, TweenInfo.new(0.12, Enum.EasingStyle.Quad), { Scale = press.scale }):Play()
		press.ghost, press.caption = ghost, caption
		if press.list then
			press.list.ScrollingEnabled = false
		end
		follow(press.at)
	end

	-- A hero was pressed. list: the scrolling list it sits in, if any.
	local function begin(id: string, input: InputObject, list: ScrollingFrame?)
		local touch = input.UserInputType == Enum.UserInputType.Touch
		if press or not (touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
			return
		end
		local point = Vector2.new(input.Position.X, input.Position.Y)
		local mine = { id = id, input = input, touch = touch, list = list, from = point, at = point }
		press = mine
		dragged = false
		if touch and list then
			task.delay(HOLD, function()
				if press == mine and not (mine :: any).ghost then
					start()
				end
			end)
		end
	end

	local function isPress(input: InputObject): boolean
		return if press.touch then input == press.input else input.UserInputType == Enum.UserInputType.MouseMovement
	end

	UserInputService.InputChanged:Connect(function(input)
		if not press or not isPress(input) then
			return
		end
		if not press.touch and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
			finish(nil) -- let go outside the window
			return
		end
		press.at = Vector2.new(input.Position.X, input.Position.Y)
		if press.ghost then
			follow(press.at)
			return
		end
		local moved = press.at - press.from
		if moved.Magnitude < START then
			return
		end
		if press.touch and press.list and math.abs(moved.X) < math.abs(moved.Y) * 1.2 then
			press = nil -- a swipe: the list scrolls
		else
			start()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if not press then
			return
		end
		if press.touch and input == press.input or not press.touch and input.UserInputType == Enum.UserInputType.MouseButton1 then
			if press.ghost then
				follow(Vector2.new(input.Position.X, input.Position.Y))
			end
			finish(press and press.target)
		end
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		finish(nil)
	end)
	gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if not gui.Enabled then
			finish(nil)
		end
	end)

	return {
		begin = begin,
		dragged = function(): boolean
			return dragged
		end,
	}
end

return DragDrop

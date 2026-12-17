--!strict
-- Damage, healing and effect words that pop up over a unit. Used by battles and by the practice
-- fight on the Units page, so both read the same.

local TweenService = game:GetService("TweenService")

local UIKit = require(script.Parent:WaitForChild("UIKit"))

local HOLD = 0.7 -- seconds a number stays fully visible at 1x speed
local FADE = 0.45 -- seconds it then takes to fade out
local SHORTEST = 0.65 -- seconds on screen in total, however fast the battle runs
local GAP = 0.28 -- seconds between two numbers on the same unit
local POP = 0.14 -- seconds a new number takes to rise into place
local LINES = 5 -- numbers one unit can show above each other

local FloatText = {}

-- How long a number holds and fades at this battle speed.
function FloatText.times(speed: number): (number, number)
	local share = math.max(1 / speed, SHORTEST / (HOLD + FADE))
	return HOLD * share, FADE * share
end

-- field = the frame the units stand in.
-- Returns show(id, unit, text, color, speed, height): id and unit = who it is about and their
-- frame, height = height of one line as a share of the field.
function FloatText.new(field: GuiObject)
	local nextAt: { [string]: number } = {} -- when the next number on this unit may start
	local lines: { [string]: { [number]: TextLabel } } = {} -- what each unit shows now, lowest first

	return function(id: string, unit: GuiObject, text: string, color: Color3, speed: number, height: number)
		local now = os.clock()
		local startAt = math.max(now, nextAt[id] or 0)
		nextAt[id] = startAt + GAP / speed
		task.delay(startAt - now, function()
			if not unit.Parent then
				return
			end
			local taken = lines[id]
			if not taken then
				taken = {}
				lines[id] = taken
			end
			-- The lowest free line, so numbers stack upwards. With none free, the oldest makes room.
			local line, oldest = nil, 1
			for i = 1, LINES do
				local other = taken[i]
				if not other or not other.Parent then
					line = i
					break
				elseif (other:GetAttribute("Shown") :: number) < (taken[oldest]:GetAttribute("Shown") :: number) then
					oldest = i
				end
			end
			if not line then
				line = oldest
				taken[oldest]:Destroy()
			end

			local step = height * 0.86
			local x = unit.Position.X.Scale - 0.015
			-- Units near the top edge start lower, so a full stack still fits on the field.
			local lowest = math.max(unit.Position.Y.Scale - 0.02, step * (LINES - 1))
			local rest = lowest - step * ((line :: number) - 1)
			local label = UIKit.label({
				Name = "FloatText",
				Text = text,
				TextColor3 = color,
				Size = UDim2.fromScale(0.16, height),
				Position = UDim2.fromScale(x, rest + 0.04),
				ZIndex = 12,
				MaxText = 34,
			})
			label:SetAttribute("Shown", os.clock())
			taken[line :: number] = label
			label.Parent = field

			local hold, fade = FloatText.times(speed)
			TweenService:Create(label, TweenInfo.new(POP, Enum.EasingStyle.Quad), { Position = UDim2.fromScale(x, rest) }):Play()
			task.delay(hold, function()
				if not label.Parent then
					return
				end
				local info = TweenInfo.new(fade)
				TweenService:Create((label :: any).TextOutline, info, { Transparency = 1 }):Play()
				local out = TweenService:Create(label, info, { TextTransparency = 1 })
				out.Completed:Once(function()
					label:Destroy()
				end)
				out:Play()
			end)
		end)
	end
end

return FloatText

--!strict
-- Duo fights: the row of preset signal buttons, the partner's signals, and the mark on a "Focus this one" enemy.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Social = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Social"):WaitForChild("Social"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))

local SHOW_SECONDS = 3
local MARK_SECONDS = 5
local MARGIN = 0.25 -- the buttons come back a little after the server's limit, so a tap is never lost to lag

local DuoSignals = {}

-- infoOf: the layer above a unit that holds its name and health. fire: sends a signal to the server.
function DuoSignals.new(root: Instance, infoOf: (string) -> Frame?, fire: (id: string, target: string?) -> ())
	local bar = UIKit.make("Frame", {
		Name = "DuoSignals",
		Position = UDim2.fromScale(0.16, 0.175),
		Size = UDim2.fromScale(0.68, 0.075),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 12,
	}, {
		UIKit.make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0.01, 0),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}) :: Frame
	bar.Parent = root
	local note = UIKit.label({
		Name = "SignalNote",
		Position = UDim2.fromScale(0.25, 0.255),
		Size = UDim2.fromScale(0.5, 0.05),
		Text = "",
		TextColor3 = UIKit.COLORS.ready,
		ZIndex = 12,
	})
	note.Parent = root

	local buttons: { TextButton } = {}
	local times: { number } = {}
	local picking = false
	local noteId = 0

	local function say(text: string, seconds: number?)
		noteId += 1
		local id = noteId
		note.Text = text
		if seconds then
			task.delay(seconds, function()
				if noteId == id then
					note.Text = ""
				end
			end)
		end
	end
	local function setPicking(on: boolean)
		picking = on
		say(if on then "Tap an enemy to mark it" else "")
	end
	local function refresh()
		local ready = Social.signalReady(times, os.clock() - MARGIN)
		for _, b in buttons do
			b.Active, b.AutoButtonColor = ready, ready
			b.BackgroundColor3 = if ready then UIKit.COLORS.blue else UIKit.COLORS.panelLight
			b.TextColor3 = if ready then UIKit.COLORS.text else UIKit.COLORS.muted
		end
		return ready
	end
	local function mark(target: string)
		local info = infoOf(target)
		if not info then
			return
		end
		local old = info:FindFirstChild("SignalFocusMark")
		if old then
			old:Destroy()
		end
		local label = UIKit.label({
			Name = "SignalFocusMark",
			Position = UDim2.fromScale(-0.1, -0.12),
			Size = UDim2.fromScale(1.2, 0.2),
			Text = "FOCUS",
			TextColor3 = UIKit.COLORS.ready,
		})
		label.Parent = info
		task.delay(MARK_SECONDS, function()
			label:Destroy()
		end)
	end
	local function send(id: string, target: string?)
		if not refresh() then
			return
		end
		table.insert(times, os.clock())
		fire(id, target)
		say("You: " .. (Social.signal(id) or ""), SHOW_SECONDS)
		task.spawn(function()
			while not refresh() do
				task.wait(0.25)
			end
		end)
	end

	for i, signal in Social.Signals do
		local b = UIKit.button({
			Name = "Signal_" .. signal.id,
			Size = UDim2.fromScale(0.155, 1),
			LayoutOrder = i,
			Text = signal.text,
			MaxText = 16,
		})
		b.Activated:Connect(function()
			if signal.id == "focus" then
				if picking or refresh() then
					setPicking(not picking)
				end
				return
			end
			picking = false
			send(signal.id)
		end)
		b.Parent = bar
		table.insert(buttons, b)
	end
	refresh()

	return {
		setOpen = function(open: boolean)
			bar.Visible = open
			setPicking(false)
		end,
		-- True if the tap on this enemy was the answer to "Focus this one".
		pick = function(target: string): boolean
			if not picking then
				return false
			end
			setPicking(false)
			send("focus", target)
			mark(target)
			return true
		end,
		show = function(from: string, id: any, target: any)
			local text = Social.signal(id)
			if not text then
				return
			end
			say(from .. ": " .. text, SHOW_SECONDS)
			if typeof(target) == "string" then
				mark(target)
			end
		end,
	}
end

return DuoSignals

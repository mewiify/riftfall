--!strict
-- Decides what plays when: music for each place in the game, effects for battle events,
-- a click for every button. It only listens, so the screens need no sound code of their own.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Sound = require(script.Parent:WaitForChild("Sound"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild("RiftfallRemotes")
local battleEvent = remotes:WaitForChild("BattleEvent") :: RemoteEvent

-- Which music list each mode's fights use.
local MODE_MUSIC: { [string]: string } = {
	campaign = "campaign",
	tutorial = "campaign",
	tower = "bold",
	duo = "bold",
	boss = "boss",
}

Sound.music("hub")

-- Battle --------------------------------------------------------------------------------

-- Hits land a moment after the swing starts, so the hit sounds wait a little.
local HIT_DELAY = 0.25

local EVENT_SOUNDS: { [string]: string } = {
	burnApplied = "fire",
	detonate = "fire",
	poisonApplied = "poison",
	chillApplied = "ice",
	frozen = "ice",
	shieldGain = "shield",
	shieldBreak = "hit",
	heal = "heal",
	regenGain = "heal",
	cleanse = "heal",
	rescue = "heal",
	rallyGain = "buff",
	marked = "buff",
	extraTurn = "buff",
	combo = "magic",
	taunt = "shield",
	defeat = "pop",
}

local function playBattleEvents(events: { any })
	local now: { string } = {}
	local later: { string } = {}
	for _, e in events do
		if e.type == "attack" then
			table.insert(now, "swing")
		elseif e.type == "ability" then
			table.insert(now, "magic")
		elseif e.type == "damage" then
			if (e.amount or 0) > 0 then
				table.insert(later, if e.kind == "burn" then "fire" elseif e.kind == "poison" then "poison" else "hit")
			elseif (e.absorbed or 0) > 0 then
				table.insert(later, "shield")
			end
		elseif e.type == "heal" and (e.amount or 0) <= 0 then
			continue
		elseif EVENT_SOUNDS[e.type] then
			table.insert(later, EVENT_SOUNDS[e.type])
		end
	end
	for _, name in now do
		Sound.play(name)
	end
	if #later > 0 then
		task.delay(HIT_DELAY, function()
			for _, name in later do
				Sound.play(name)
			end
		end)
	end
end

local backToHub = 0
battleEvent.OnClientEvent:Connect(function(message: { [string]: any })
	local kind = message.type
	if kind == "start" then
		backToHub += 1
		Sound.music(MODE_MUSIC[message.mode] or "campaign")
	elseif kind == "turn" or kind == "action" then
		if message.events then
			playBattleEvents(message.events)
		end
	elseif kind == "end" then
		if message.result == "win" then
			Sound.sting("victory")
			if message.rewards then
				task.delay(0.6, Sound.play, "coins")
			end
		elseif message.result ~= "quit" then
			Sound.sting("defeat")
		end
		-- Auto replay starts the next fight right away; otherwise go back to the cozy music.
		backToHub += 1
		local token = backToHub
		task.delay(4, function()
			if token == backToHub then
				Sound.music("hub")
			end
		end)
	elseif kind == "replayStopped" then
		backToHub += 1
		Sound.music("hub")
	end
end)

-- Buttons -------------------------------------------------------------------------------

-- The click plays on press, not on Activated: the hub redraws (and so destroys) its buttons
-- inside their own Activated handlers, which would cut our handler off.
local hooked: { [GuiButton]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function hook(inst: Instance)
	if inst:IsA("GuiButton") and not hooked[inst] then
		hooked[inst] = true
		inst.InputBegan:Connect(function(input)
			local t = input.UserInputType
			if (t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch) and inst.Selectable then
				Sound.play("click")
			end
		end)
	end
end
for _, inst in playerGui:GetDescendants() do
	hook(inst)
end
playerGui.DescendantAdded:Connect(hook)

-- Summons have their own sound, so the music steps back while one is on screen.
local function watchSummon(child: Instance)
	if child:IsA("ScreenGui") and child.Name == "SummonRewards" then
		Sound.duck(true)
		child.AncestryChanged:Connect(function()
			if not child:IsDescendantOf(playerGui) then
				Sound.duck(false)
			end
		end)
	end
end
for _, child in playerGui:GetChildren() do
	watchSummon(child)
end
playerGui.ChildAdded:Connect(watchSummon)

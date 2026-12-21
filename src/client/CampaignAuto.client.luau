--!strict
-- Campaign Auto retry and Auto next (Earl, 2026-12-18: both free for everyone; Gabr, 2026-12-20: both
-- can be on at once, and the switches live only in the hub's Settings popup and the Settings window).
-- The two switches are the player attributes AutoReplay (Auto retry) and AutoNext, and this script
-- tells the server. The server runs the fights, with Auto on and no story scenes: Auto next goes on to
-- the next unlocked stage after a win, and in the Tower and Winter Tower to the next floor; Auto retry fights the same stage again after a loss, and after a
-- win when Auto next has nowhere to go. When the server stops the chain (End Battle, nothing to go on
-- to), this script turns the switches off here too, so every switch shows the truth.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("RiftfallRemotes")
local battleAction = remotes:WaitForChild("BattleAction") :: RemoteEvent
local battleEvent = remotes:WaitForChild("BattleEvent") :: RemoteEvent

local sent: string | false = false -- what the server was last told

local function current(): string | false
	local retry = player:GetAttribute("AutoReplay") == true
	local onward = player:GetAttribute("AutoNext") == true
	if retry and onward then
		return "both"
	elseif retry then
		return "replay"
	elseif onward then
		return "next"
	end
	return false
end

local function tell()
	local now = current()
	if now ~= sent then
		sent = now
		battleAction:FireServer("setCampaignAuto", now)
	end
end

-- Set the switches to a value without telling the server back (it already knows).
local function show(value: string | false)
	sent = value
	player:SetAttribute("AutoReplay", value == "replay" or value == "both")
	player:SetAttribute("AutoNext", value == "next" or value == "both")
end

player:GetAttributeChangedSignal("AutoReplay"):Connect(tell)
player:GetAttributeChangedSignal("AutoNext"):Connect(tell)

battleEvent.OnClientEvent:Connect(function(message: { [string]: any })
	if message.type == "end" and message.campaignAuto ~= nil then -- campaign, Tower and Winter Tower fights
		show(message.campaignAuto)
	elseif message.type == "replayStopped" and message.mode == "campaign" then
		show(false)
	elseif message.type == "campaignAuto" then -- carried over after an idle rejoin
		local v = message.value
		show(if v == "replay" or v == "next" or v == "both" then v else false)
	end
end)

show(false)

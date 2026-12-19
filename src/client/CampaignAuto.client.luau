--!strict
-- Campaign auto replay and auto next stage (Earl, 2026-12-18: both free for everyone).
-- The two switches are the player attributes AutoReplay and AutoNext. Only one can be on. Anything on
-- this client may flip them (the Replay and Next buttons in HubView, or an older shop switch for AutoNext),
-- and this script tells the server. The server runs the fights: after a campaign win it starts the
-- same stage again (replay) or the next unlocked stage (next), with Auto on and no story scenes. It
-- stops on a loss, End Battle, the last stage, or when the switch goes off, and then this script
-- turns the switches off here too, so every button shows the truth.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("RiftfallRemotes")
local battleAction = remotes:WaitForChild("BattleAction") :: RemoteEvent
local battleEvent = remotes:WaitForChild("BattleEvent") :: RemoteEvent

local sent: string | false = false -- what the server was last told

local function current(): string | false
	if player:GetAttribute("AutoReplay") == true then
		return "replay"
	elseif player:GetAttribute("AutoNext") == true then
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
	player:SetAttribute("AutoReplay", value == "replay")
	player:SetAttribute("AutoNext", value == "next")
end

-- Turning one on turns the other off.
player:GetAttributeChangedSignal("AutoReplay"):Connect(function()
	if player:GetAttribute("AutoReplay") == true and player:GetAttribute("AutoNext") == true then
		player:SetAttribute("AutoNext", false)
	end
	tell()
end)
player:GetAttributeChangedSignal("AutoNext"):Connect(function()
	if player:GetAttribute("AutoNext") == true and player:GetAttribute("AutoReplay") == true then
		player:SetAttribute("AutoReplay", false)
	end
	tell()
end)

battleEvent.OnClientEvent:Connect(function(message: { [string]: any })
	if message.type == "end" and message.mode == "campaign" and message.campaignAuto ~= nil then
		show(message.campaignAuto)
	elseif message.type == "replayStopped" and message.mode == "campaign" then
		show(false)
	elseif message.type == "campaignAuto" then -- carried over after an idle rejoin
		show(if message.value == "replay" or message.value == "next" then message.value else false)
	end
end)

show(false)

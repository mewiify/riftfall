--!strict
-- Roblox disconnects a player after 20 minutes without input. While auto replay is farming, the
-- player is sent to a fresh server of the same place first, and the farming carries on there.

local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")

local Rejoin = {}

-- wins counts boss replay wins. stage and chain are set for campaign auto replay ("replay") or auto next stage ("next").
export type Farm = { speed: number, wins: number, stage: number?, chain: string? }

local LEAVE_WAIT = 25 -- seconds to wait for the teleport before giving up

-- Moves a player to a server of this place. Returns false if they are still here.
function Rejoin.teleport(player: Player, options: TeleportOptions): boolean
	if game.PlaceId == 0 then
		return false -- an unpublished place has nowhere to go
	end
	local failed = false
	local connection = TeleportService.TeleportInitFailed:Connect(function(who, result, message)
		if who == player then
			failed = true
			warn("Rejoin failed:", result.Name, message)
		end
	end)
	local ok, err = pcall(function()
		TeleportService:TeleportAsync(game.PlaceId, { player }, options)
	end)
	if not ok then
		warn("Rejoin failed:", err)
	end
	local started = os.clock()
	while ok and not failed and player.Parent == Players and os.clock() - started < LEAVE_WAIT do
		task.wait(0.25)
	end
	connection:Disconnect()
	return player.Parent ~= Players
end

-- Returns false if the player is still here, so the farming can go on in this server.
function Rejoin.send(player: Player, farm: Farm): boolean
	local options = Instance.new("TeleportOptions")
	options:SetTeleportData({ farm = farm })
	if game.PrivateServerOwnerId ~= 0 then
		options.VipServerId = game.PrivateServerId -- stay in the same private server
	end
	return Rejoin.teleport(player, options)
end

-- What the player was farming when they were sent here. The client can fake this, so it only
-- holds settings the player can change anyway.
function Rejoin.arrived(player: Player): Farm?
	local data: any = player:GetJoinData().TeleportData
	local farm = typeof(data) == "table" and data.farm
	if typeof(farm) ~= "table" then
		return nil
	end
	local wins = if typeof(farm.wins) == "number" and farm.wins == farm.wins then math.clamp(math.floor(farm.wins), 0, 1e6) else 0
	local stage = if typeof(farm.stage) == "number" and farm.stage == farm.stage then math.clamp(math.floor(farm.stage), 1, 1e6) else nil
	local chain = if farm.chain == "replay" or farm.chain == "next" then farm.chain else nil
	return {
		speed = if farm.speed == 2 then 2 else 1,
		wins = wins,
		stage = if chain then stage else nil, -- BattleService also checks the stage is unlocked
		chain = if stage then chain else nil,
	}
end

return Rejoin

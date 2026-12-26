--!strict
-- Roblox disconnects a player after 20 minutes without input. Before that, a farming
-- player or one waiting in the hub is sent to a fresh server of the same place, and carries on there.
-- Roblox may pick a server that still runs an older published version, which would put the player
-- back on an old game (old UI and all). So the teleport carries the version it came from, and a
-- server that is older sends the player on again (see Rejoin.outdated).

local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")

local Rejoin = {}

-- wins counts boss replay wins; 0 wins and no stage means the player was only waiting in the hub. stage and chain are set for campaign Auto retry ("replay"), Auto next ("next") or both ("both").
-- version is the newest place version the player has been on; hops counts moves made to escape older servers.
export type Farm = { speed: number, wins: number, stage: number?, chain: string?, version: number?, hops: number? }

local LEAVE_WAIT = 25 -- seconds to wait for the teleport before giving up
local MAX_HOPS = 3 -- moves to try to escape older servers before staying put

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
	local stamped = table.clone(farm)
	stamped.version = math.max(game.PlaceVersion, farm.version or 0)
	options:SetTeleportData({ farm = stamped })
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
	local chain = if farm.chain == "replay" or farm.chain == "next" or farm.chain == "both" then farm.chain else nil
	local version = if typeof(farm.version) == "number" and farm.version == farm.version then math.clamp(math.floor(farm.version), 0, 1e9) else nil
	local hops = if typeof(farm.hops) == "number" and farm.hops == farm.hops then math.clamp(math.floor(farm.hops), 0, MAX_HOPS) else 0
	return {
		speed = if farm.speed == 2 or farm.speed == 3 then farm.speed else 1, -- BattleService checks the Rift Pass before using 3
		wins = wins,
		stage = if chain then stage else nil, -- BattleService also checks the stage is unlocked
		chain = if stage then chain else nil,
		version = version,
		hops = hops,
	}
end

-- True when this server runs an older version than the one the player was moved from, and there
-- are hops left to look for an up-to-date server. A faked version only costs the player a few moves.
function Rejoin.outdated(farm: Farm): boolean
	return farm.version ~= nil and game.PlaceVersion < farm.version and (farm.hops or 0) < MAX_HOPS
end

-- Sends the player on from an older server, keeping what they were farming.
function Rejoin.moveOn(player: Player, farm: Farm): boolean
	local next = table.clone(farm)
	next.hops = (farm.hops or 0) + 1
	return Rejoin.send(player, next)
end

return Rejoin

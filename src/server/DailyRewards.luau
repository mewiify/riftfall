--!strict
-- Server side of daily tasks and the login calendar (rules in Shared/Progression/Dailies).
-- Other server scripts report progress here; DailyService.server.luau answers the client.
-- Save entry: data.dailies (Earl OK'd the new save entries 2026-12-17 when picking the options).
-- Weekly goals live inside it too (data.dailies.week and .weekly, Gabr's OK 2026-12-19), and so does the day
-- the all-done bonus was last paid (data.dailies.bonusDay, Gabr's OK 2026-12-19).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerData = require(script.Parent.PlayerData)
local GuildGoals = require(script.Parent.GuildGoals)
local DailyChallenge = require(script.Parent.DailyChallenge)
local Progression = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression")
local Dailies = require(Progression:WaitForChild("Dailies"))
local Tower = require(Progression:WaitForChild("Tower"))
local BossChallenge = require(Progression:WaitForChild("BossChallenge"))

-- Nothing here waits at require time: BattleService requires this module before other scripts run.
-- The DailyUpdate event is made by DailyService.server.luau (or here, on first use).
local function updateEvent(): RemoteEvent?
	local remotes = ReplicatedStorage:FindFirstChild("RiftfallRemotes")
	if not remotes then
		return nil
	end
	local event = remotes:FindFirstChild("DailyUpdate")
	if not event then
		event = Instance.new("RemoteEvent")
		event.Name = "DailyUpdate"
		event.Parent = remotes
	end
	return event :: RemoteEvent
end

local DailyRewards = {}

local function openModes(data: any): { [string]: boolean }
	local dailies = data.dailies
	local wonToday = typeof(dailies) == "table" and dailies.challengeDay == Dailies.dayNumber(os.time())
	return {
		tower = Tower.unlocked(data.stage, data.campaignDone),
		boss = BossChallenge.unlocked(data.stage, data.campaignDone),
		-- The Daily Challenge task is offered only where the Daily Challenge is in the game (server/DailyChallenge).
		challenge = script.Parent:FindFirstChild("DailyChallenge") ~= nil and not PlayerData.needsTutorial(data)
			and not wonToday, -- won already: it is locked until tomorrow, so a swap must not offer it
		newStage = not data.campaignDone, -- nothing new to clear once the campaign is done
	}
end

-- The player's daily save, rolled over to today. Creates it the first time.
function DailyRewards.save(player: Player, data: any): Dailies.Save
	local save = Dailies.fix(data.dailies)
	data.dailies = save
	Dailies.refresh(save, Dailies.dayNumber(os.time()), player.UserId, openModes(data))
	Dailies.refreshWeek(save, Dailies.weekNumber(os.time()))
	return save
end

function DailyRewards.view(player: Player, data: any): { [string]: any }
	local save = DailyRewards.save(player, data)
	local view = Dailies.view(save, os.time())
	view.challenge = DailyChallenge.view(save, os.time(), PlayerData.highestCleared(data)) -- the Daily Challenge card on the Rewards page
	view.tutorialDone = not PlayerData.needsTutorial(data) -- saves older than the tutorial count as done
	return view
end

local function push(player: Player, data: any)
	local event = updateEvent()
	if event then
		event:FireClient(player, DailyRewards.view(player, data))
	end
end

-- Reports progress, e.g. record(player, "levelUp"). Safe to call from anywhere on the server.
function DailyRewards.record(player: Player, stat: string, amount: number?)
	local data = PlayerData.get(player)
	if not data or (amount or 1) <= 0 then
		return
	end
	if Dailies.record(DailyRewards.save(player, data), stat, amount) then
		push(player, data)
	end
end

-- Call once when a battle ends. `summary` is BattleStats:summary(); modes are
-- "campaign", "tower", "boss", "duo", "dailyChallenge" and "tutorial" (the tutorial does not count).
function DailyRewards.battleEnded(player: Player, mode: string, result: string, summary: { any }?)
	if mode == "tutorial" or result == "quit" then
		return
	end
	GuildGoals.battleEnded(player, mode, result, summary) -- guild weekly goals
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local save = DailyRewards.save(player, data)
	local moved = false
	if result == "win" then
		moved = Dailies.record(save, "win", 1) or moved
	end
	if mode == "tower" or mode == "boss" then
		moved = Dailies.record(save, mode, 1) or moved
	elseif mode == "dailyChallenge" then
		moved = Dailies.record(save, "challenge", 1) or moved
	end
	local combos = 0
	for _, row in summary or {} do
		if row.side == "P" then
			combos += row.combos or 0
		end
	end
	if combos > 0 then
		moved = Dailies.record(save, "combo", combos) or moved
	end
	if moved then
		push(player, data)
	end
end

local function pay(data: any, reward: Dailies.Reward)
	data.gems += reward.gems
	data.cores += reward.cores
	data.gold += reward.gold or 0
end

-- Client requests. Each returns ok and a result or a reason.
local handlers: { [string]: (Player, any, any) -> (boolean, any) } = {
	get = function(_player: Player, _data: any, _arg: any): (boolean, any)
		return true, nil
	end,
	claimTask = function(player: Player, data: any, index: any): (boolean, any)
		if typeof(index) ~= "number" then
			return false, "No such task"
		end
		local gems, reason = Dailies.claimTask(DailyRewards.save(player, data), index // 1)
		if not gems then
			return false, reason
		end
		pay(data, { gems = gems, cores = 0 })
		return true, { gems = gems, cores = 0 }
	end,
	claimWeekly = function(player: Player, data: any, index: any): (boolean, any)
		if typeof(index) ~= "number" or index ~= index then
			return false, "No such goal"
		end
		local gems, reason = Dailies.claimWeekly(DailyRewards.save(player, data), index // 1)
		if not gems then
			return false, reason
		end
		pay(data, { gems = gems, cores = 0 })
		return true, { gems = gems, cores = 0 }
	end,
	swap = function(player: Player, data: any, index: any): (boolean, any)
		if typeof(index) ~= "number" then
			return false, "No such task"
		end
		return Dailies.swap(DailyRewards.save(player, data), index // 1, player.UserId, openModes(data))
	end,
	claimBonus = function(player: Player, data: any, _arg: any): (boolean, any)
		local reward, reason = Dailies.claimBonus(DailyRewards.save(player, data))
		if not reward then
			return false, reason
		end
		pay(data, reward)
		return true, reward
	end,
	claimCalendar = function(player: Player, data: any, _arg: any): (boolean, any)
		local reward, reason = Dailies.claimCalendar(DailyRewards.save(player, data), Dailies.dayNumber(os.time()))
		if not reward then
			return false, reason
		end
		pay(data, reward)
		return true, reward
	end,
	claimAll = function(player: Player, data: any, _arg: any): (boolean, any)
		local total = Dailies.claimAll(DailyRewards.save(player, data), Dailies.dayNumber(os.time()))
		if total.gems == 0 and total.cores == 0 and (total.gold or 0) == 0 then
			return false, "Nothing to collect yet"
		end
		pay(data, total)
		return true, total
	end,
}
DailyRewards.handlers = handlers

return DailyRewards

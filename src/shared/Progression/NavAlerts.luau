--!strict
-- The small dots on the hub's menu buttons (Update 1): a dot means something there is waiting for the player.
-- Everything is worked out from the hub state the client already has, so nothing new is saved or sent.
-- No Roblox services in here, so Lune can test it. Rewards keeps its own dot (offline pay and claims) in HubView.

local Rules = require(script.Parent.Rules)
local StageStars = require(script.Parent.StageStars)

local NavAlerts = {}

-- How many star-ups "Star up all" would do right now. heroes: the hub's list ({ id, stars, dupes }) or a map.
function NavAlerts.starUps(heroes: { [any]: any }, gold: number): number
	local preview = {}
	for key, hero in heroes do
		local id = if type(key) == "string" then key else hero.id
		if id then
			preview[id] = { stars = hero.stars, dupes = hero.dupes }
		end
	end
	local steps = Rules.starUpAll(preview, gold)
	local count = 0
	for _, step in steps do
		count += step.to - step.from
	end
	return count
end

-- Campaign star chests that are earned but not opened yet. saved: the save's stageStars ({ stages, chests }).
function NavAlerts.chestsReady(saved: any, stageCount: number): number
	if not saved then
		return 0
	end
	local count = 0
	for chapter = 1, StageStars.chapterOf(stageCount) do
		local total = StageStars.inChapter(saved.stages or {}, chapter, stageCount)
		for k, need in StageStars.CHEST_STARS do
			if total >= need and not (saved.chests or {})[StageStars.chestKey(chapter, k)] then
				count += 1
			end
		end
	end
	return count
end

-- Expeditions that are back and can be collected. now: server time in seconds.
function NavAlerts.expeditionsBack(away: { any }?, now: number): number
	local count = 0
	for _, trip in away or ({} :: { any }) do
		if now >= trip.ends then
			count += 1
		end
	end
	return count
end

-- Which menu buttons get a dot. state: the hub state (PlayerData.view). now: server time in seconds.
function NavAlerts.compute(state: any, now: number): { [string]: boolean }
	local dots = {}
	if state.heroes and NavAlerts.starUps(state.heroes, state.gold or 0) > 0 then
		dots.units = true
	end
	if NavAlerts.chestsReady(state.stageStars, state.stageCount or 0) > 0 then
		dots.campaign = true
	end
	if state.expeditionsOpen and state.expeditions and NavAlerts.expeditionsBack(state.expeditions.away, now) > 0 then
		dots.modes = true
	end
	return dots
end

return NavAlerts

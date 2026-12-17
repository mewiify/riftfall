-- Economy and pacing: whole new-player careers (summon, level up, fight, replay) with the real fight code,
-- plus the rules for offline rewards, level costs and how many gems each mode pays out.
-- The careers use fixed seeds, so the numbers only move when the game changes.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Afk = require(Shared.Progression.Afk)
local Campaign = require(Shared.Progression.Campaign)
local Config = require(Shared.Progression.Config)
local Rules = require(Shared.Progression.Rules)
local Tower = require(Shared.Progression.Tower)
local DuoTower = require(Shared.Progression.DuoTower)
local BossChallenge = require(Shared.Progression.BossChallenge)
local Dailies = require(Shared.Progression.Dailies)
local Shop = require(Shared.Progression.Shop)

local function round(v, places)
	local m = 10 ^ (places or 2)
	return math.floor(v * m + 0.5) / m
end

-- Profiles of players. n = careers in a quick and a full run.
local PROFILES = {
	{ id = "auto", label = "Auto player (best team, gold spread over the team)", opts = { last = 50 }, n = { 40, 400 } },
	{ id = "casual", label = "Casual player (random team, random upgrades)", opts = { last = 30, casual = true }, n = { 32, 200 } },
	{ id = "good", label = "Thoughtful player (looks ahead before each move)", opts = { last = 20, skill = "good" }, n = { 0, 40 } },
}

return {
	-- One worker's share of careers: job = { opts, n, seed0 }.
	worker = function(job, t)
		local Sim = t.load("tests/lune/Sim.luau")
		local out = {}
		for _, c in Sim.careers(job.opts, job.n, job.seed0) do
			table.insert(out, { losses = c.losses, replays = c.replays, levels = c.levels, pulls = c.pulls, quit = c.quit or 0 })
		end
		return out
	end,

	run = function(t)
		-- Offline (AFK) rewards: never negative, never less for waiting longer, capped.
		for _, highest in { 1, 5, 10, 25, #Campaign } do
			for _, bonus in { 0, Config.AfkWelcomeSeconds } do
				local save = { stage = 0, clear = 0, bonus = bonus }
				local lastGold, lastXp = -1, -1
				for _, seconds in { 0, 1, 59, 60, 600, 3600, 4 * 3600, Config.AfkCapSeconds - 1, Config.AfkCapSeconds, Config.AfkCapSeconds + 1, 10 * Config.AfkCapSeconds } do
					local pay = Afk.pay(save, highest, seconds)
					local label = string.format("highest %d, bonus %d, %d s", highest, bonus, seconds)
					t.check(pay.gold >= 0 and pay.xp >= 0 and pay.gold == math.floor(pay.gold) and pay.xp == math.floor(pay.xp), "AFK pay is whole and never negative", label)
					t.check(pay.gold >= lastGold and pay.xp >= lastXp, "waiting longer never pays less", label)
					lastGold, lastXp = pay.gold, pay.xp
				end
				t.check(Afk.pay(save, highest, 10 * Config.AfkCapSeconds).gold == Afk.pay(save, highest, Config.AfkCapSeconds).gold, "AFK time is capped", "highest " .. highest)
				t.check(Afk.pay(save, highest, 0).gold == 0, "no time away pays nothing", "highest " .. highest)
			end
		end
		local rng = Random.new(42)
		for _ = 1, t.n(200, 2000) do
			local save = { stage = 0, clear = 0, bonus = 0 }
			local highest, bestRate = 1, 0
			for _ = 1, 20 do
				highest = math.min(#Campaign, highest + rng:NextInteger(0, 3))
				Afk.record(save, highest, rng:NextInteger(math.max(1, highest - 3), highest), rng:NextNumber(10, 300))
				if save.stage > 0 then
					local rate = Campaign[save.stage].rewards.gold / save.clear
					t.check(rate >= bestRate - 1e-9, "a new AFK record never lowers the pay rate", "")
					bestRate = rate
				end
			end
		end
		t.metric("afk.fullCapGold.stage10", Afk.pay({ stage = 10, clear = 60, bonus = 0 }, 10, Config.AfkCapSeconds).gold, 0, "AFK: gold for a full cap at 1-10 (60 s clears)")

		-- Level costs and refunds
		local gold, cores = 0, 0
		local hero = Rules.newHero()
		while true do
			local g, c = Rules.levelCost(hero)
			if not g then
				break
			end
			gold += g
			cores += c
			hero.level += 1
			hero.goldSpent = (hero.goldSpent or 0) + g
			hero.coresSpent = (hero.coresSpent or 0) + c
		end
		t.check(hero.level == Config.MaxLevel, "heroes can level up to the max", "stopped at " .. hero.level)
		local rg, rc = Rules.refund(hero)
		t.check(rg <= gold and rc <= cores and rg >= 0 and rc >= 0, "a refund never pays back more than was spent", string.format("%d/%d gold, %d/%d cores", rg, gold, rc, cores))
		t.metric("goldToMaxHero", gold, 0, "Gold to take one hero from level 1 to max")
		t.metric("coresToMaxHero", cores, 0, "Rift Cores to take one hero to max")

		-- Gems each mode pays once (first clears and one-time rewards), in ten-pulls.
		local campaignGems, towerGems, duoGems = 0, 0, 0
		for _, stage in Campaign do
			campaignGems += stage.rewards.gems
		end
		for n = 1, 100 do
			towerGems += Tower.floor(n).rewards.gems
			duoGems += DuoTower.floor(n).rewards.gems
		end
		local trackGems = 0
		for tier = 1, Shop.Track.tiers do
			trackGems += Shop.trackReward(tier).gems
		end
		local calendar = 0
		for _, r in Dailies.CALENDAR do
			calendar += r.gems
		end
		local rows = {
			{ "Starting gems", Config.StartingGems },
			{ "Campaign first clears (all 50 stages)", campaignGems },
			{ "Tower floors 1-100", towerGems },
			{ "Duo Tower floors 1-100 (per season)", duoGems },
			{ "Clock Boss first win", BossChallenge.FIRST_WIN.gems },
			{ "Free season track (30 tiers)", trackGems },
			{ "28-day login calendar", calendar },
		}
		local text = { "| Source | Gems | Ten-pulls |", "|---|---|---|" }
		for _, r in rows do
			table.insert(text, string.format("| %s | %d | %.1f |", r[1], r[2], r[2] / Config.SummonTenCost))
			t.metric("gems." .. string.gsub(r[1], "%W", ""), r[2], 0, "Gems: " .. r[1])
		end
		t.note("One-time gem sources (a ten-pull costs " .. Config.SummonTenCost .. "):\n\n" .. table.concat(text, "\n"))

		-- New-player careers, split over several lune processes.
		for _, profile in PROFILES do
			local n = t.n(profile.n[1], profile.n[2])
			if n > 0 then
				local jobs, per = {}, math.ceil(n / 4)
				for w = 0, 3 do
					table.insert(jobs, { opts = profile.opts, n = per, seed0 = w * per })
				end
				local all = {}
				for _, part in t.parallel("economy", jobs, 4) do
					for _, c in part do
						table.insert(all, c)
					end
				end
				local last = profile.opts.last
				local text2 = { "| Stage | Reached | Won first try | Avg replays | Worst 10% replays | Quit here | Avg team level | Pulls so far |", "|---|---|---|---|---|---|---|---|" }
				for i = 1, last do
					local reached, first, quit, sum, lv, pu, won, list = 0, 0, 0, 0, 0, 0, 0, {}
					for _, c in all do
						local losses = c.losses[i]
						if losses then
							reached += 1
							first += if losses == 0 then 1 else 0
							quit += if c.quit == i then 1 else 0
							sum += c.replays[i]
							table.insert(list, c.replays[i])
							if c.levels[i] then
								won += 1
								lv += c.levels[i]
								pu += c.pulls[i]
							end
						end
					end
					table.sort(list)
					if reached > 0 then
						table.insert(text2, string.format("| %s | %d%% | %d%% | %.1f | %d | %d%% | %.1f | %.0f |", Campaign[i].name, math.floor(reached / #all * 100 + 0.5), math.floor(first / reached * 100 + 0.5),
							sum / reached, list[math.ceil(#list * 0.9)], math.floor(quit / reached * 100 + 0.5), lv / math.max(1, won), pu / math.max(1, won)))
					end
					if i % 10 == 0 or i == last then
						local done = 0
						for _, c in all do
							done += if c.levels[i] then 1 else 0
						end
						local replays = 0
						for _, c in all do
							for s = i - 9, i do
								replays += c.replays[s] or 0
							end
						end
						local key = profile.id .. ".stage" .. i
						t.metric(key .. ".cleared", round(done / #all, 2), 0.1, string.format("%s: share who clear %s", profile.id, Campaign[i].name))
						t.metric(key .. ".replays", round(replays / #all, 1), math.max(2, replays / #all * 0.2), string.format("%s: replays per player in stages %d-%d", profile.id, i - 9, i))
					end
				end
				local quitAt = {}
				for _, c in all do
					if c.quit > 0 then
						quitAt[c.quit] = (quitAt[c.quit] or 0) + 1
					end
				end
				local walls = {}
				for i = 1, last do
					local count = quitAt[i] or 0
					if count / #all >= 0.1 then
						table.insert(walls, string.format("%s (%d%% quit)", Campaign[i].name, math.floor(count / #all * 100 + 0.5)))
					end
				end
				t.note(string.format("**%s**, %d careers (a player quits after 30 replays on one stage):%s\n\n%s", profile.label, #all,
					if #walls > 0 then " walls where 10%+ quit: " .. table.concat(walls, ", ") .. "." else "", table.concat(text2, "\n")))
			end
		end
	end,
}

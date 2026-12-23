-- The work behind tests/lune/challenge_refit.luau, loaded like game code so `game` and `require(Shared.X)` work.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local BattleEngine = require(Shared.Combat.BattleEngine)
local Rules = require(Shared.Progression.Rules)
local HeroData = require(Shared.Combat.HeroData)
local DailyChallenge = require(game:GetService("ServerScriptService"):WaitForChild("Server"):WaitForChild("DailyChallenge"))
local MARGIN = 0.03 -- tools/balance/challenges.py passes a smaller one for challenges this one cannot fit

local function wins(entry, team, scale): boolean
	local e = table.clone(entry)
	e.scale = scale
	team = DailyChallenge.normalize(team)
	local b = BattleEngine.new(team, e.enemies, DailyChallenge.battleOptions(e, team))
	while true do
		local _, canAct = b:startTurn()
		if canAct then
			b:resolveAction(nil)
		end
		local result = b:endTurn()
		if result then
			return result == "win"
		end
	end
end
-- The highest enemy level this team beats, to about 1%.
local function best(entry, team): number
	local lo, hi = math.log(entry.scale / 4), math.log(entry.scale * 4)
	for _ = 1, 10 do
		local mid = (lo + hi) / 2
		if wins(entry, team, math.exp(mid)) then
			lo = mid
		else
			hi = mid
		end
	end
	return math.exp(lo)
end
local function key(t) return table.concat(t.Front, ",") .. "|" .. table.concat(t.Back, ",") end

return function(share: number, shares: number, margin: number?)
MARGIN = margin or MARGIN
for i, entry in DailyChallenge.LIST do
	if (i - 1) % shares ~= share then
		continue
	end
	local owned = {}
	for _, id in entry.pool do
		owned[id] = Rules.newHero()
	end
	local fills = { Rules.powerFill(owned, 5), Rules.autoFill(owned, 5) }
	local ok = wins(entry, entry.answer, entry.scale)
	for _, f in fills do
		ok = ok and not wins(entry, f, entry.scale)
	end
	if ok then
		continue
	end
	local fill = 0
	for _, f in fills do
		fill = math.max(fill, best(entry, f))
	end
	-- The answer as it is, else the strongest pool team (2 front, 3 back) that the fill teams aren't.
	local pick, top = entry.answer, best(entry, entry.answer)
	if top < fill * (1 + MARGIN) / (1 - MARGIN) then
		local fronts, backs = {}, {}
		for _, id in entry.pool do
			if HeroData[id].rowBuff.Front and id ~= "Pyre" then
				table.insert(fronts, id)
			end
			if HeroData[id].rowBuff.Back then
				table.insert(backs, id)
			end
		end
		local skip = { [key(fills[1])] = true, [key(fills[2])] = true }
		for a = 1, #fronts do
			for b = a + 1, #fronts do
				for c = 1, #backs do
					for d = c + 1, #backs do
						for e = d + 1, #backs do
							local team = { Front = { fronts[a], fronts[b] }, Back = { backs[c], backs[d], backs[e] } }
							local used = { [fronts[a]] = 1, [fronts[b]] = 1 }
							if used[backs[c]] or used[backs[d]] or used[backs[e]] or skip[key(team)] then
								continue
							end
							local s = best(entry, team)
							if s > top then
								pick, top = team, s
							end
						end
					end
				end
			end
		end
	end
	if top >= fill * (1 + MARGIN) / (1 - MARGIN) then
		local scale = math.sqrt(top * (1 - MARGIN) * fill * (1 + MARGIN)) -- halfway (on a log scale) between the two limits
		if wins(entry, pick, scale) and not wins(entry, fills[1], scale) and not wins(entry, fills[2], scale) then
			print(string.format("%d %.2f %s", i, scale, key(pick)))
			continue
		end
	end
	print(string.format("%d none %.3f %.3f", i, top, fill))
end
end

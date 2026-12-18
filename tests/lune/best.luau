-- Endgame check: plays each team on campaign stages and Tower floors, SEEDS times each, on Auto.
--   lune run tests/lune/best TEAMS.txt LEVEL STARS SEEDS PLACES SHARE SHARES [changes.json]
-- TEAMS.txt: one "front,front|back,back,back" per line. PLACES: e.g. "50,-50" (stage 50 = 5-10, -50 = Tower floor 50).
-- Prints per team and place: "team place wins noDeaths" (counts out of SEEDS).
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local BestTeam = require("./roblox")("tests/lune/BestTeam.luau")

local a = process.args
if a[8] then
	require("./roblox")("tests/lune/TeamPower.luau").set(serde.decode("json", fs.readFile(a[8])))
end
local level, stars, seeds = tonumber(a[2]) :: number, tonumber(a[3]) :: number, tonumber(a[4]) :: number
local places = string.split(a[5], ",")
local n = 0
for line in string.gmatch(fs.readFile(a[1]), "[^\r\n]+") do
	if n % tonumber(a[7]) == tonumber(a[6]) then
		local rows = string.split(line, "|")
		local team = { Front = if rows[1] == "" then {} else string.split(rows[1], ","), Back = if rows[2] == "" then {} else string.split(rows[2], ",") }
		for _, p in places do
			local wins, clean = 0, 0
			for s = 1, seeds do
				local won, fell = BestTeam.fight(team, tonumber(p) :: number, level, stars, s)
				wins += if won then 1 else 0
				clean += if won and fell == 0 then 1 else 0
			end
			print(line, p, wins, clean)
		end
	end
	n += 1
end

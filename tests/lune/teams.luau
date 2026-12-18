-- Measures teams (see TeamPower.luau). Prints one line per team: "front,front|back,back,back camp pvp boss".
--   lune run tests/lune/teams random COUNT SEED [changes.json]
--   lune run tests/lune/teams file TEAMS.txt SHARE SHARES [changes.json]    every SHARES-th line, starting at SHARE (0 first)
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local TeamPower = require("./roblox")("tests/lune/TeamPower.luau")

local a = process.args
local changes = if a[1] == "file" then a[5] else a[4]
if changes then
	TeamPower.set(serde.decode("json", fs.readFile(changes)))
end
local list = {}
if a[1] == "file" then
	local n = 0
	for line in string.gmatch(fs.readFile(a[2]), "[^\r\n]+") do
		if n % tonumber(a[4]) == tonumber(a[3]) then
			local rows = string.split(line, "|")
			table.insert(list, { Front = string.split(rows[1], ","), Back = string.split(rows[2], ",") })
		end
		n += 1
	end
else
	list = TeamPower.random(tonumber(a[2]), tonumber(a[3]))
end
for _, team in list do
	local s = TeamPower.strength(team)
	print(string.format("%s|%s %.4f %.4f %.4f", table.concat(team.Front, ","), table.concat(team.Back, ","), s.camp, s.pvp, s.boss))
end

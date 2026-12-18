-- Writes the files the fast C simulator reads (see tools/balance/README.md), from the game code as it is now:
--   lune run tests/lune/export [TEAMS] [SEED]      data.txt (heroes, enemies, rules, opponents) and TEAMS random teams (default 20000)
local fs = require("@lune/fs")
local process = require("@lune/process")
local TeamPower = require("./roblox")("tests/lune/TeamPower.luau")

fs.writeFile("tools/balance/data.txt", TeamPower.export() .. "\n")
local lines = {}
for _, team in TeamPower.random(tonumber(process.args[1]) or 20000, tonumber(process.args[2]) or 1) do
	table.insert(lines, table.concat(team.Front, ",") .. "|" .. table.concat(team.Back, ","))
end
fs.writeFile("tools/balance/teams.txt", table.concat(lines, "\n") .. "\n")
print(`wrote tools/balance/data.txt and {#lines} teams to tools/balance/teams.txt`)

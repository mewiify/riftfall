-- Writes the files the fast C simulator reads (see tools/balance/README.md), from the game code as it is now:
--   lune run tests/lune/export [TEAMS] [SEED]      data.txt (heroes, enemies, rules, opponents), teams.txt (TEAMS random
--   teams, default 20000) and every.txt (every team of 1 to 5 heroes in rows that suit them, for auto fill)
local fs = require("@lune/fs")
local process = require("@lune/process")
local load = require("./roblox")
local TeamPower = load("tests/lune/TeamPower.luau")
local HeroData = load("src/shared/Combat/HeroData.luau")

fs.writeFile("tools/balance/data.txt", TeamPower.export() .. "\n")
local lines = {}
for _, team in TeamPower.random(tonumber(process.args[1]) or 20000, tonumber(process.args[2]) or 1) do
	table.insert(lines, table.concat(team.Front, ",") .. "|" .. table.concat(team.Back, ","))
end
fs.writeFile("tools/balance/teams.txt", table.concat(lines, "\n") .. "\n")

local ids = {}
for id in HeroData do
	table.insert(ids, id)
end
table.sort(ids)
-- Every group of `n` heroes that suit a row.
local function groups(row: string, n: number): { { string } }
	local out = {}
	local function add(group: { string }, from: number)
		if #group == n then
			table.insert(out, group)
			return
		end
		for i = from, #ids do
			local def = HeroData[ids[i]]
			if (def.row == row or def.rowBuff[row]) and not (row == "Front" and ids[i] == "Pyre") then -- as in search.py
				local more = table.clone(group)
				table.insert(more, ids[i])
				add(more, i + 1)
			end
		end
	end
	add({}, 1)
	return out
end
local every = {}
for size = 5, 1, -1 do
	for front = math.max(1, size - 3), math.min(2, size) do
		local backs = groups("Back", size - front)
		for _, f in groups("Front", front) do
			for _, b in backs do
				local twice = false
				for _, id in f do
					twice = twice or table.find(b, id) ~= nil
				end
				if not twice then
					table.insert(every, table.concat(f, ",") .. "|" .. table.concat(b, ","))
				end
			end
		end
	end
end
fs.writeFile("tools/balance/every.txt", table.concat(every, "\n") .. "\n")
print(`wrote tools/balance: data.txt, {#lines} teams to teams.txt, {#every} teams to every.txt`)

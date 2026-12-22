--!native
-- Turns the same team dump tested_teams reads into src/shared/Progression/TeamModel.luau: what each hero is worth
-- in each row and what each pair adds, for each team size, so auto fill can rate teams the list does not have.
--   lune run tests/lune/team_model DUMP [camp=0.7 boss=0.3 pvp=0]
-- DUMP must be the dump of every team (see tools/balance/README.md). Fitted by least squares: a team's score
-- is the average of its size, plus its hero-in-row values, plus its pair-in-rows bonuses (log units).
local fs = require("@lune/fs")
local process = require("@lune/process")
local DateTime = require("@lune/datetime")

local OUT = "src/shared/Progression/TeamModel.luau"
local RIDGE, STEPS = 0.1, 300

local dump = process.args[1]
if not dump then
	print("usage: lune run tests/lune/team_model DUMP [camp=0.7 boss=0.3 pvp=0]")
	process.exit(1)
end
local weights = { camp = 0.7, boss = 0.3, pvp = 0 }
for i = 2, #process.args do
	local key, value = string.match(process.args[i], "^(%a+)=([%d%.%-]+)$")
	assert(key and weights[key] and tonumber(value), "expected camp=, boss= or pvp= with a number, got " .. process.args[i])
	weights[key] = tonumber(value)
end

type Size = { index: { [string]: number }, names: { string }, rows: { { number } }, scores: { number }, total: number }
local sizes: { [number]: Size } = {}
for size = 3, 5 do -- players start with 3 heroes and 3 slots
	sizes[size] = { index = {}, names = {}, rows = {}, scores = {}, total = 0 }
end

-- Features: "Id F" per hero and row, "IdA F IdB B" per pair (ids in order) and their rows.
local function feature(size: Size, name: string): number
	local i = size.index[name]
	if not i then
		table.insert(size.names, name)
		i = #size.names
		size.index[name] = i
	end
	return i
end

for line in string.gmatch(fs.readFile(dump), "[^\r\n]+") do
	local front, back, camp, pvp, boss = string.match(line, "^([^|%s]+)|(%S+)%s+(%S+)%s+(%S+)%s+(%S+)")
	if not front then
		continue
	end
	local team = {}
	for r, list in { front, back } do
		for _, id in string.split(list, ",") do
			table.insert(team, { id = id, row = if r == 1 then "F" else "B" })
		end
	end
	table.sort(team, function(a, b)
		return a.id < b.id
	end)
	local size, used = sizes[#team], {}
	for i, a in team do
		table.insert(used, feature(size, `{a.id} {a.row}`))
		for j = i + 1, #team do
			table.insert(used, feature(size, `{a.id} {a.row} {team[j].id} {team[j].row}`))
		end
	end
	local score = weights.camp * tonumber(camp) + weights.pvp * tonumber(pvp) + weights.boss * tonumber(boss)
	table.insert(size.rows, used)
	table.insert(size.scores, score)
	size.total += score
end
local function block(data: { [string]: { [string]: string } }, order: { string }): string
	local keys, out = {}, {}
	for key in data do
		table.insert(keys, key)
	end
	table.sort(keys)
	for _, key in keys do
		local parts = {}
		for _, slot in order do
			if data[key][slot] then
				table.insert(parts, `{slot} = {data[key][slot]}`)
			end
		end
		table.insert(out, `\t\t\t\t["{key}"] = \{ {table.concat(parts, ", ")} },`)
	end
	return table.concat(out, "\n")
end

-- Fits one team size and returns its part of the module.
local function solve(number: number, size: Size): string
	local rows, scores, names = size.rows, size.scores, size.names
	local mean, n = size.total / #rows, #names

	-- Conjugate gradient on (X'X + ridge) w = X'(y - mean), preconditioned by the diagonal.
	local function zeros(): { number }
		return table.create(n, 0)
	end
	local function apply(v: { number }): { number }
		local out = zeros()
		for _, used in rows do
			local sum = 0
			for _, f in used do
				sum += v[f]
			end
			for _, f in used do
				out[f] += sum
			end
		end
		for f = 1, n do
			out[f] += RIDGE * v[f]
		end
		return out
	end
	local w, residual, diag = zeros(), zeros(), table.create(n, RIDGE)
	for t, used in rows do
		for _, f in used do
			residual[f] += scores[t] - mean
			diag[f] += 1
		end
	end
	local p, rz = zeros(), 0
	for f = 1, n do
		p[f] = residual[f] / diag[f]
		rz += residual[f] * p[f]
	end
	for _ = 1, STEPS do
		if rz < 1e-12 then
			break
		end
		local ap = apply(p)
		local pap = 0
		for f = 1, n do
			pap += p[f] * ap[f]
		end
		local alpha, next = rz / pap, 0
		for f = 1, n do
			w[f] += alpha * p[f]
			residual[f] -= alpha * ap[f]
			next += residual[f] * residual[f] / diag[f]
		end
		for f = 1, n do
			p[f] = residual[f] / diag[f] + next / rz * p[f]
		end
		rz = next
	end

	local miss, spread = 0, 0
	for t, used in rows do
		local guess = mean
		for _, f in used do
			guess += w[f]
		end
		miss += (scores[t] - guess) ^ 2
		spread += (scores[t] - mean) ^ 2
	end
	local fit = 1 - miss / spread

	local heroes, pairsOf = {}, {}
	for f, name in names do
		local part = string.split(name, " ")
		local value = string.format("%.4f", w[f])
		if #part == 2 then
			heroes[part[1]] = heroes[part[1]] or {}
			heroes[part[1]][part[2]] = value
		else
			local key = `{part[1]},{part[3]}`
			pairsOf[key] = pairsOf[key] or {}
			pairsOf[key][part[2] .. part[4]] = value
		end
	end
	print(string.format("%d heroes: %d teams, fit %.3f", number, #rows, fit))
	return table.concat({
		string.format("\t\t[%d] = { -- %d teams; explains %.1f%% of the differences between them", number, #rows, 100 * fit),
		string.format("\t\t\tmean = %.4f,", mean),
		"\t\t\theroes = {",
		block(heroes, { "F", "B" }),
		"\t\t\t},",
		"\t\t\tpairs = {",
		block(pairsOf, { "FF", "FB", "BF", "BB" }),
		"\t\t\t},",
		"\t\t},",
	}, "\n")
end

local parts = {}
for number = 3, 5 do
	local size = sizes[number]
	assert(#size.rows > 0, `{dump} has no teams of {number}: dump every.txt`)
	table.insert(parts, solve(number, size))
end
fs.writeFile(OUT, table.concat({
	"--!strict",
	"-- GENERATED by tests/lune/team_model.luau. Do not edit by hand: regenerate it instead (tools/balance/README.md).",
	"-- For each team size: what a hero is worth in the Front (F) or Back (B) row and what a pair adds by their rows",
	"-- (first id's row, then the second's), in log units, fitted to the exact results of every team. Rules.autoFill reads it.",
	"return {",
	`\tmade = "{DateTime.now():formatLocalTime("%Y-%m-%d")}",`,
	"\tsizes = {",
	table.concat(parts, "\n"),
	"\t},",
	"}",
	"",
}, "\n"))
print("wrote " .. OUT)

-- Duo Tower climb test: how high random pairs get at several strengths, with the real floors and fight code.
-- In the repo folder:  lune run tests/lune/duo [pairs per strength] [tries per floor]
-- Strength is the hero multiplier from levels and stars: 1 = level 1, 5.31 = level 30 with 5 stars.
local process = require("@lune/process")
local serde = require("@lune/serde")
local task = require("@lune/task")
local Sim = require("./roblox")("tests/lune/DuoSim.luau")

local STRENGTHS = { 1.5, 2.5, 3.5, 4.5, 5.31 }
local CAP = 120

if process.args[1] == "worker" then
	local mult, n, seed, tries = tonumber(process.args[2]), tonumber(process.args[3]), tonumber(process.args[4]), tonumber(process.args[5])
	local rng = Sim.Random.new(seed)
	math.randomseed(seed)
	local out = {}
	for i = 1, n do
		local a = Sim.layout(Sim.randomTeam(rng, 5), 2)
		local b = Sim.layout(Sim.randomTeam(rng, 5), 2)
		out[i] = Sim.climb(a, b, mult, tries, CAP)
	end
	print(serde.encode("json", out))
	return
end

local pairs = tonumber(process.args[1]) or 24
local tries = tonumber(process.args[2]) or 3
print(string.format("%d random pairs per strength, %d tries per floor. Floors reached (10th / median / 90th percentile):", pairs, tries))
for _, mult in STRENGTHS do
	local all, left = {}, 4
	for w = 1, 4 do
		task.spawn(function()
			local r = process.exec("lune", { "run", "tests/lune/duo", "worker", tostring(mult), tostring(math.ceil(pairs / 4)), tostring(w * 7919 + math.floor(mult * 100)), tostring(tries) })
			if not r.ok then
				error(r.stderr)
			end
			for _, v in serde.decode("json", r.stdout) do
				table.insert(all, v)
			end
			left -= 1
		end)
	end
	while left > 0 do
		task.wait(0.05)
	end
	table.sort(all)
	local function at(p)
		return all[math.max(1, math.ceil(#all * p))]
	end
	print(string.format("  strength %.2f:  %3d / %3d / %3d", mult, at(0.1), at(0.5), at(0.9)))
end

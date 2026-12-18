-- Suggests the 3-star round limit for every campaign stage (Earl's pick, 2026-12-18: set per stage
-- from the simulator, about 25% above what a fair team needs).
-- A "fair team" is a sim player on Auto at the moment they first win the stage: the level and heroes a
-- player normally has when they get there. The limit is 25% above the median rounds of that win.
-- In the repo folder:  lune run tools/sim/round_limits [careers]
local process = require("@lune/process")
local serde = require("@lune/serde")
local task = require("@lune/task")

local N = tonumber(process.args[1]) or 400
local WORKERS = tonumber(process.env.WORKERS) or 8
local MARGIN = 1.25
local opts = { last = 50, patience = 60 }

local all, left = {}, WORKERS
local share = math.ceil(N / WORKERS)
for w = 1, WORKERS do
	task.spawn(function()
		local out = process.exec("lune", { "run", "tests/lune/balance", "worker", serde.encode("json", opts), tostring(share), tostring((w - 1) * share) })
		if not out.ok then
			error(out.stderr)
		end
		for _, career in serde.decode("json", out.stdout) do
			table.insert(all, career)
		end
		left -= 1
	end)
end
while left > 0 do
	task.wait(0.05)
end

local lines, limits = { "stage  wins  median  p25  p75  max  limit  within%  noLoss%  oneLoss%" }, {}
for i = 1, opts.last do
	local list = {}
	for _, c in all do
		local r = c.rounds[i] or c.rounds[tostring(i)]
		if r then
			table.insert(list, r)
		end
	end
	table.sort(list)
	if #list == 0 then
		table.insert(lines, string.format("%-6d no wins", i))
		table.insert(limits, 0)
		continue
	end
	local function at(q)
		return list[math.clamp(math.ceil(#list * q), 1, #list)]
	end
	local median = at(0.5)
	local limit = math.ceil(median * MARGIN)
	local within, clean, one = 0, 0, 0
	for _, c in all do
		local l = c.lost[i] or c.lost[tostring(i)]
		clean += if l == 0 then 1 else 0
		one += if l and l <= 1 then 1 else 0
	end
	for _, r in list do
		within += if r <= limit then 1 else 0
	end
	table.insert(limits, limit)
	table.insert(lines, string.format("%-6d %4d  %6d  %3d  %3d  %3d  %5d  %6.1f  %6.1f  %6.1f", i, #list, median, at(0.25), at(0.75), list[#list], limit, within / #list * 100, clean / #list * 100, one / #list * 100))
end
print(table.concat(lines, "\n"))
print("limits = { " .. table.concat(limits, ", ") .. " }")

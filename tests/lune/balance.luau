-- Plays whole new-player careers with the real fight code, on several CPU cores. No Studio needed.
-- In the repo folder:  lune run tests/lune/balance jobs.json
-- jobs.json: [ { "name": "easier 1-9", "n": 400, "opts": { "replayGems": 20, "last": 20, "stages": { "9": { "scale": 1.85 } } } } ]
-- All options and the columns of the table are explained in Sim.luau. Without a file it plays today's game.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local task = require("@lune/task")
local Sim = require("./roblox")("tests/lune/Sim.luau")

local WORKERS = tonumber(process.env.WORKERS) or 8 -- CPU threads to use; set WORKERS for more
local args = process.args

if args[1] == "worker" then -- one core's share, see below
	local opts = serde.decode("json", args[2])
	if opts.changes then -- try other hero numbers (same keys as TeamPower.set)
		require("./roblox")("tests/lune/TeamPower.luau").set(opts.changes)
	end
	print(serde.encode("json", Sim.careers(opts, tonumber(args[3]), tonumber(args[4]))))
	return
end

local jobs = if args[1] then serde.decode("json", fs.readFile(args[1])) else { { name = "today", opts = { last = 20 } } }
for _, job in jobs do
	local all, left = {}, WORKERS
	local share = math.ceil((job.n or 400) / WORKERS)
	for w = 1, WORKERS do
		task.spawn(function()
			local out = process.exec("lune", { "run", "tests/lune/balance", "worker", serde.encode("json", job.opts), tostring(share), tostring((w - 1) * share + (job.seed or 0)) })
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
	print("== " .. job.name .. "\n" .. Sim.report(job.opts, all))
end

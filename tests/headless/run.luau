-- Runs the whole game without Studio: every scenario in tests/headless/scenarios boots the real server scripts in
-- a fake Roblox, has fake players use them, and checks what happened.
--
--   lune run tests/headless/run                 -- every scenario
--   lune run tests/headless/run boot shop       -- only scenarios whose file name contains "boot" or "shop"
--   lune run tests/headless/run -- --verbose    -- also print the game's own print/warn output
--
-- A scenario is a module returning { name = "...", run = function(t) ... end }. `t` has:
--   t.universe(opts)  a fresh game (see lib/Universe.luau)    t.check(cond, message)   records a failure
--   t.equal(a, b, what)                                        t.note(text)             printed under the result
--   t.clean(universe) fails on script errors and stuck threads, and prints warnings and "not faked" notes

local fs = require("@lune/fs")
local process = require("@lune/process")

local Universe = require("./lib/Universe")

local args = process.args
local verbose = table.find(args, "--verbose") ~= nil
local filters = {}
for _, a in args do
	if a:sub(1, 2) ~= "--" then
		table.insert(filters, a)
	end
end

local files = {}
for _, name in fs.readDir("tests/headless/scenarios") do
	if name:match("%.luau$") then
		local keep = #filters == 0
		for _, f in filters do
			if name:find(f, 1, true) then
				keep = true
			end
		end
		if keep then
			table.insert(files, name)
		end
	end
end
table.sort(files)

local failedCount, passedCount = 0, 0

local function indent(text: string): string
	return "      " .. text:gsub("\n", "\n      ")
end

for _, file in files do
	local scenario = require("./scenarios/" .. file:gsub("%.luau$", ""))
	local failures, notes = {}, {}
	local universes = {}
	local t = {}
	function t.universe(opts)
		opts = opts or {}
		if opts.verbose == nil then
			opts.verbose = verbose
		end
		local u = Universe.new(opts)
		table.insert(universes, u)
		return u
	end
	function t.check(cond, message)
		if not cond then
			table.insert(failures, message or "check failed")
		end
		return cond
	end
	function t.equal(a, b, what)
		return t.check(a == b, `{what or "value"}: expected {tostring(b)}, got {tostring(a)}`)
	end
	function t.note(text)
		table.insert(notes, text)
	end
	function t.clean(u, opts)
		opts = opts or {}
		local report = u:report()
		for _, e in report.errors do
			local allowed = false
			for _, pattern in opts.allowErrors or {} do
				if e:find(pattern) then
					allowed = true
				end
			end
			if not allowed then
				table.insert(failures, "script error: " .. e)
			end
		end
		for _, s in u.scheduler:stuck(opts.stuckAfter or 10) do
			-- waiting for a child or a module that never comes is a bug; waiting for a player's input is normal
			local line = `stuck: [{s.owner and s.owner.label or "?"}] {s.what}`
			if s.what:find("WaitForChild") or s.what:find("^require%(") then
				table.insert(failures, line .. "\n" .. s.trace)
			elseif verbose then
				table.insert(notes, "waiting: " .. line)
			end
		end
		for _, w in report.warnings do
			local ignored = false
			for _, pattern in opts.ignoreWarnings or {} do
				if w:find(pattern) then
					ignored = true
				end
			end
			if not ignored then
				table.insert(notes, "warning: " .. w)
			end
		end
		for _, n in report.notes do
			table.insert(notes, n)
		end
	end
	local ok, err = pcall(scenario.run, t)
	if not ok then
		table.insert(failures, "scenario crashed: " .. tostring(err))
	end
	local name = scenario.name or file
	if #failures == 0 then
		passedCount += 1
		print(`PASS  {name}`)
	else
		failedCount += 1
		print(`FAIL  {name}`)
		for _, f in failures do
			print(indent(f))
		end
	end
	local seen = {}
	for _, n in notes do
		if not seen[n] then
			seen[n] = true
			print(indent(n))
		end
	end
end

print(`\n{passedCount} passed, {failedCount} failed`)
if failedCount > 0 then
	process.exit(1)
end

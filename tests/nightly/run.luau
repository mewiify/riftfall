-- Overnight test run: checks the whole game's rules without Studio and without anyone judging the result.
--
--   lune run tests/nightly/run              quick run (about 2 minutes), the one to use before a merge
--   lune run tests/nightly/run full         the overnight run: many more fights and careers (about 10 to 15 minutes)
--   lune run tests/nightly/run quick engine content    only these suites
--   lune run tests/nightly/run full --update-baseline  accept today's numbers as the new normal
--
-- Run it in the repo folder. It writes tests/nightly/out/report.md (for people) and report.json (for tools),
-- prints a short summary, and exits with code 1 if anything FAILED.
--
-- Three kinds of result, so nobody has to read every number:
--   FAIL    something is broken: a crash, an impossible state, content nobody can beat, bad data.
--   WARN    a number moved away from the saved baseline (tests/nightly/baseline.json), or looks odd.
--           Expected after an approved balance change: check it, then run with --update-baseline.
--   metric  a measured number, kept in the report and compared with the baseline next time.
-- Suites live in tests/nightly/suites/. Each returns { run = function(t) ... end }, see `context` below.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local task = require("@lune/task")
local load = require("../lune/roblox")

local SUITES = { "data", "engine", "content", "economy", "days", "regression", "existing" }
local OUT = "tests/nightly/out"
local BASELINE = "tests/nightly/baseline.json"
local LUNE = process.env.LUNE or "lune"

local args = process.args

-- Worker mode: another copy of this script runs one suite's share of slow work on its own CPU core.
if args[1] == "worker" then
	local suite = load("tests/nightly/suites/" .. args[2] .. ".luau")
	print(serde.encode("json", suite.worker(serde.decode("json", args[3]), { load = load, fs = fs, serde = serde, process = process })))
	return
end

local mode, update, only = "quick", false, {}
for _, a in args do
	if a == "quick" or a == "full" then
		mode = a
	elseif a == "--update-baseline" then
		update = true
	elseif table.find(SUITES, a) then
		table.insert(only, a)
	else
		error("unknown argument " .. a .. " (use quick, full, --update-baseline or a suite name: " .. table.concat(SUITES, ", ") .. ")")
	end
end

local baselineAll = if fs.isFile(BASELINE) then serde.decode("json", fs.readFile(BASELINE)) else {}
local baseline = baselineAll[mode] or {}

local results = { fails = {}, warns = {}, metrics = {}, notes = {}, suites = {} }
local byKey = { fails = {}, warns = {} }
local current = ""

local function note(kind, name, detail)
	local key = current .. ": " .. name
	local entry = byKey[kind][key]
	if not entry then
		entry = { suite = current, name = name, count = 0, details = {} }
		byKey[kind][key] = entry
		table.insert(results[kind], entry)
	end
	entry.count += 1
	if detail and #entry.details < 5 then
		table.insert(entry.details, tostring(detail))
	end
end

local function sameValue(a, b, tol)
	if type(a) == "number" and type(b) == "number" then
		return math.abs(a - b) <= (tol or 0) + 1e-9
	end
	return a == b
end

-- What every suite gets.
local context = {
	mode = mode,
	full = mode == "full",
	lune = LUNE,
	-- Lune's own libraries: suites are loaded like game code, where require() only knows game modules.
	fs = fs,
	serde = serde,
	process = process,
	load = load, -- loads any repo file as game code, e.g. t.load("tests/lune/Sim.luau")
}
-- quick or full size of a loop
function context.n(quick, full)
	return if mode == "full" then full else quick
end
-- A rule that must hold. Returns ok so callers can stop early.
function context.check(ok, name, detail)
	local suite = results.suites[current]
	suite.checks += 1
	if not ok then
		suite.failed += 1
		note("fails", name, detail)
	end
	return ok
end
function context.warn(name, detail)
	note("warns", name, detail)
end
-- A line or table for the report, kept as it is.
function context.note(text)
	table.insert(results.notes, { suite = current, text = text })
end
-- A measured number (or short text). tol = how far it may move from the baseline before a WARN.
-- hidden = keep it out of the report's metrics table (still compared and saved).
function context.metric(key, value, tol, label, hidden)
	key = current .. "." .. key
	local old = baseline[key]
	table.insert(results.metrics, { key = key, value = value, old = old, tol = tol, label = label, hidden = hidden })
	if old ~= nil and not sameValue(value, old, tol) then
		note("warns", "changed from baseline", string.format("%s: %s -> %s%s", label or key, tostring(old), tostring(value), if tol and tol > 0 then " (allowed +-" .. tol .. ")" else ""))
	end
end
-- Runs `fn(job)` for each job in other lune processes, a few at a time. Returns the results in order.
function context.parallel(suiteName, jobs, workers)
	local out, left, nextJob = {}, #jobs, 1
	for _ = 1, math.min(workers or 4, #jobs) do
		task.spawn(function()
			while nextJob <= #jobs do
				local i = nextJob
				nextJob += 1
				local res = process.exec(LUNE, { "run", "tests/nightly/run", "worker", suiteName, serde.encode("json", jobs[i]) })
				if not res.ok then
					error("worker " .. suiteName .. " job " .. i .. " failed:\n" .. res.stderr)
				end
				out[i] = serde.decode("json", res.stdout)
				left -= 1
			end
		end)
	end
	while left > 0 do
		task.wait(0.05)
	end
	return out
end
function context.exec(program, list)
	return process.exec(program, list)
end

local started = os.clock()
for _, name in SUITES do
	if #only == 0 or table.find(only, name) then
		current = name
		results.suites[name] = { checks = 0, failed = 0, seconds = 0, error = nil }
		local t0 = os.clock()
		local ok, err = pcall(function()
			load("tests/nightly/suites/" .. name .. ".luau").run(context)
		end)
		if not ok then
			results.suites[name].error = tostring(err)
			note("fails", "suite crashed", err)
		end
		results.suites[name].seconds = os.clock() - t0
		print(string.format("%-11s %5d checks  %3d failed  %6.1fs%s", name, results.suites[name].checks, results.suites[name].failed, results.suites[name].seconds, if ok then "" else "  CRASHED"))
	end
end
local seconds = os.clock() - started

-- Report ------------------------------------------------------------------------------------------
local commit = process.exec("git", { "rev-parse", "--short", "HEAD" })
local branch = process.exec("git", { "rev-parse", "--abbrev-ref", "HEAD" })
local status = if #results.fails > 0 then "FAIL" elseif #results.warns > 0 then "PASS with warnings" else "PASS"
local lines = {
	"# Riftfall nightly tests: " .. status,
	"",
	string.format("Mode **%s**, commit `%s` on `%s`, %s UTC, %.0f s.", mode, if commit.ok then (string.gsub(commit.stdout, "%s", "")) else "?", if branch.ok then (string.gsub(branch.stdout, "%s", "")) else "?", os.date("!%Y-%m-%d %H:%M"), seconds),
	"",
	"| Suite | Checks | Failed | Seconds |",
	"|---|---|---|---|",
}
for _, name in SUITES do
	local s = results.suites[name]
	if s then
		table.insert(lines, string.format("| %s | %d | %d%s | %.1f |", name, s.checks, s.failed, if s.error then " (crashed)" else "", s.seconds))
	end
end
local function section(title, kind, empty)
	table.insert(lines, "")
	table.insert(lines, "## " .. title)
	if #results[kind] == 0 then
		table.insert(lines, empty)
	end
	for _, e in results[kind] do
		table.insert(lines, string.format("- **%s: %s**%s", e.suite, e.name, if e.count > 1 then string.format(" (%d times)", e.count) else ""))
		for _, d in e.details do
			table.insert(lines, "  - " .. string.gsub(d, "\n", "\n    "))
		end
	end
end
section("Failures (something is broken)", "fails", "None.")
section("Warnings (check, then accept with --update-baseline)", "warns", "None.")
local bySuite = {}
for _, n in results.notes do
	bySuite[n.suite] = bySuite[n.suite] or {}
	table.insert(bySuite[n.suite], n.text)
end
for _, name in SUITES do
	if bySuite[name] then
		table.insert(lines, "")
		table.insert(lines, "## " .. name)
		for _, text in bySuite[name] do
			table.insert(lines, "")
			table.insert(lines, text)
		end
	end
end
table.insert(lines, "")
table.insert(lines, "## All metrics")
table.insert(lines, "")
table.insert(lines, "| Metric | Now | Baseline |")
table.insert(lines, "|---|---|---|")
for _, m in results.metrics do
	if m.hidden then
		continue
	end
	table.insert(lines, string.format("| %s | %s | %s |", m.label or m.key, tostring(m.value), if m.old == nil then "new" else tostring(m.old)))
end

fs.writeDir(OUT)
fs.writeFile(OUT .. "/report.md", table.concat(lines, "\n") .. "\n")
local plainFails, plainWarns = results.fails, results.warns
local metricMap = {}
for _, m in results.metrics do
	metricMap[m.key] = m.value
end
fs.writeFile(OUT .. "/report.json", serde.encode("json", {
	status = status, mode = mode, seconds = seconds, suites = results.suites,
	fails = plainFails, warns = plainWarns, metrics = metricMap,
}, true))

if update then
	if #only > 0 then
		for key, value in metricMap do
			baseline[key] = value
		end
	else
		baseline = metricMap
	end
	baselineAll[mode] = baseline
	fs.writeFile(BASELINE, serde.encode("json", baselineAll, true) .. "\n")
	print("Baseline for " .. mode .. " saved to " .. BASELINE)
end

print(string.format("\n%s: %d failures, %d warnings, %d metrics, %.0f s. Report: %s/report.md", status, #plainFails, #plainWarns, #results.metrics, seconds, OUT))
for _, e in plainFails do
	print("FAIL " .. e.suite .. ": " .. e.name .. (if e.details[1] then " | " .. string.sub(e.details[1], 1, 200) else ""))
end
if #plainFails > 0 then
	process.exit(1)
end

--!strict
-- Lint and type check for src/, with a baseline so only new issues fail.
--
--   lune run tests/lint/run            check (fails on issues not in baseline.json)
--   lune run tests/lint/run --update   accept the current issues as the new baseline
--
-- Runs selene (selene.toml, selene_roblox.yml) and luau-lsp (Roblox type definitions plus a Rojo
-- sourcemap). Needs selene, luau-lsp and rojo on PATH: `rokit install` gets them. The type
-- definitions are downloaded once into .lint-cache/ and checked against a pinned SHA-256.
-- Generated files (a "Generated"/"Do not edit"/"Made by" line in the first 3 lines) are skipped.
--
-- The baseline counts issues per tool, rule and file, without line numbers, so editing a file
-- doesn't make its old issues look new. A count going up fails; going down asks you to --update.

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local stdio = require("@lune/stdio")

local LSP_VERSION = "1.53.0"
local TYPES_URL = `https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/{LSP_VERSION}/scripts/globalTypes.d.luau`
local TYPES_SHA256 = "47bcf67e52dc9a405c02d1061568ce35964ff3d7787dd2966247e63639fdf7d7"
local CACHE = ".lint-cache"
local BASELINE = "tests/lint/baseline.json"

local update = table.find(process.args, "--update") ~= nil

local function run(program: string, args: { string }): (boolean, string)
	local ok, result = pcall(process.exec, program, args)
	if not ok then
		return false, `couldn't run {program} ({result}). Run \`rokit install\` in the repo folder.`
	end
	return result.ok, result.stdout .. result.stderr
end

local function fail(message: string): never
	stdio.ewrite(message .. "\n")
	process.exit(2)
	error(message)
end

-- Type definitions, downloaded once and pinned.
if not fs.isDir(CACHE) then
	fs.writeDir(CACHE)
end
local types = `{CACHE}/globalTypes-{LSP_VERSION}.d.luau`
local function sha256(path: string): string?
	local ok, out = run("sha256sum", { path })
	return if ok then string.match(out, "^(%x+)") else nil
end
if not fs.isFile(types) or sha256(types) ~= TYPES_SHA256 then
	local ok, out = run("curl", { "-fsSL", "-o", types, TYPES_URL })
	if not ok then
		fail("couldn't download the Roblox type definitions:\n" .. out)
	end
	if sha256(types) ~= TYPES_SHA256 then
		fs.removeFile(types)
		fail("the downloaded Roblox type definitions don't match the pinned SHA-256")
	end
end

local sourcemap = `{CACHE}/sourcemap.json`
do
	local ok, out = run("rojo", { "sourcemap", "default.project.json", "-o", sourcemap })
	if not ok then
		fail("rojo sourcemap failed:\n" .. out)
	end
end

local generatedCache: { [string]: boolean } = {}
local function generated(file: string): boolean
	local cached = generatedCache[file]
	if cached ~= nil then
		return cached
	end
	local result = false
	if fs.isFile(file) then
		local n = 0
		for line in string.gmatch(fs.readFile(file), "[^\n]*") do
			n += 1
			if n > 3 then
				break
			end
			local lower = string.lower(line)
			if
				string.sub(line, 1, 2) == "--"
				and (string.find(lower, "generated", 1, true) or string.find(lower, "do not edit", 1, true) or string.find(lower, "made by", 1, true))
			then
				result = true
				break
			end
		end
	end
	generatedCache[file] = result
	return result
end

type Issue = { key: string, line: string }
local issues: { Issue } = {}

local function add(tool: string, rule: string, file: string, line: string)
	file = string.gsub(file, "\\", "/")
	if not generated(file) then
		table.insert(issues, { key = `{tool} {rule} {file}`, line = line })
	end
end

do
	local _, out = run("selene", { "--display-style", "quiet", "--no-summary", "src" })
	for line in string.gmatch(out, "[^\n]+") do -- selene prints src\file on Windows, src/file elsewhere
		local file, rule = string.match(line, "^(src[/\\][^:]+):%d+:%d+: %a+%[([%w_]+)%]")
		if file and rule then
			add("selene", rule, file, line)
		elseif string.find(line, "^ERROR") then
			fail("selene failed:\n" .. out)
		end
	end
end

do
	local _, out = run("luau-lsp", {
		"analyze",
		`--definitions={types}`,
		`--sourcemap={sourcemap}`,
		"--ignore=**/Packages/**",
		"src",
	})
	for line in string.gmatch(out, "[^\n]+") do
		local file, rule = string.match(line, "^(src/[^%(]+)%(%d+,%d+%): (%w+):")
		if file and rule then
			add("luau-lsp", rule, file, line)
		end
	end
end

local counts: { [string]: number } = {}
for _, issue in issues do
	counts[issue.key] = (counts[issue.key] or 0) + 1
end

local function sortedKeys(t: { [string]: any }): { string }
	local keys = {}
	for key in t do
		table.insert(keys, key)
	end
	table.sort(keys)
	return keys
end

if update then
	local lines = {}
	for _, key in sortedKeys(counts) do
		table.insert(lines, `\t{serde.encode("json", key)}: {counts[key]}`)
	end
	fs.writeFile(BASELINE, "{\n" .. table.concat(lines, ",\n") .. "\n}\n")
	print(`Baseline updated: {#issues} issues in {#sortedKeys(counts)} groups.`)
	process.exit(0)
end

local baseline: { [string]: number } = if fs.isFile(BASELINE) then serde.decode("json", fs.readFile(BASELINE)) else {}

local new, fewer = 0, 0
for _, key in sortedKeys(counts) do
	local was = baseline[key] or 0
	if counts[key] > was then
		new += counts[key] - was
		print(`NEW  {key}: {counts[key]} now, {was} before. Lines with this rule in this file:`)
		for _, issue in issues do
			if issue.key == key then
				print("     " .. issue.line)
			end
		end
	end
end
for _, key in sortedKeys(baseline) do
	if (counts[key] or 0) < baseline[key] then
		fewer += baseline[key] - (counts[key] or 0)
	end
end

if fewer > 0 then
	print(`{fewer} old issues are gone. Run \`lune run tests/lint/run --update\` to lock that in.`)
end
if new > 0 then
	print(`FAIL  {new} new lint or type issues (fix them, or --update if they're fine).`)
	process.exit(1)
end
print(`PASS  no new lint or type issues ({#issues} known ones in the baseline).`)

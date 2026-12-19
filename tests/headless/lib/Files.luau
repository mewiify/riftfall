-- The repo's files, read once before any game code runs. Lune's file calls pause the calling thread until the disk
-- answers, and Lune (not the fake game) resumes it, which would let game threads escape the fake clock. So every
-- file the fake game needs is read up front, from the test's own thread, and game code reads from this copy.

local fs = require("@lune/fs")
local serde = require("@lune/serde")

local Files = {}

local dirs: { [string]: { string } } = {}
local files: { [string]: string } = {}
local loaded = false

local function walk(path: string)
	if fs.isDir(path) then
		local entries = fs.readDir(path)
		table.sort(entries)
		dirs[path] = entries
		for _, e in entries do
			walk(path .. "/" .. e)
		end
	elseif fs.isFile(path) then
		files[path] = fs.readFile(path)
	end
end

local function pathsIn(node: any, out: { string })
	if type(node) ~= "table" then
		return
	end
	if type(node["$path"]) == "string" then
		table.insert(out, node["$path"])
	end
	for k, v in node do
		if type(k) == "string" and k:sub(1, 1) ~= "$" then
			pathsIn(v, out)
		end
	end
end

-- Reads default.project.json and every file it points at. Call from the test's own thread (not game code).
function Files.preload()
	if loaded then
		return
	end
	files["default.project.json"] = fs.readFile("default.project.json")
	local project = serde.decode("json", files["default.project.json"])
	local paths = {}
	pathsIn(project.tree, paths)
	for _, p in paths do
		walk(p)
	end
	loaded = true
end

local function need(path: string)
	if not loaded then
		error("Files.preload() must run before the fake game reads files", 3)
	end
end

function Files.isDir(path: string): boolean
	need(path)
	return dirs[path] ~= nil
end

function Files.isFile(path: string): boolean
	need(path)
	return files[path] ~= nil
end

function Files.readDir(path: string): { string }
	need(path)
	return table.clone(dirs[path] or error(`no folder {path} in the fake game's files`, 2))
end

function Files.readFile(path: string): string
	need(path)
	return files[path] or error(`no file {path} in the fake game's files`, 2)
end

return Files

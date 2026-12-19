-- Lets Lune (no Studio needed) load our game modules: `game`, `script` and `require(Shared.Combat.X)` work
-- as in Roblox, but read straight from src/. Only rule code works this way, nothing that needs a screen or players.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local task = require("@lune/task")

local FOLDERS = { ["game/ReplicatedStorage/Shared"] = "src/shared", ["game/ServerScriptService/Server"] = "src/server" }

local load

-- The file behind an Instance path, or nil if it is not one of our modules.
local function fileOf(path: string): string?
	for from, to in FOLDERS do
		if string.sub(path, 1, #from + 1) == from .. "/" then
			local base = to .. string.sub(path, #from + 1)
			return if fs.isDir(base) then base .. "/init.luau" else base .. ".luau"
		end
	end
	return nil
end

-- A stand-in for an Instance: it only knows its path.
local function node(path: string): any
	return setmetatable({ path = path }, {
		__index = function(_, key)
			if key == "Parent" then
				return node((string.gsub(path, "/[^/]+$", "")))
			elseif key == "FindFirstChild" then
				return function(_, name)
					local file = fileOf(path .. "/" .. name)
					return if file and not fs.isFile(file) then nil else node(path .. "/" .. name)
				end
			elseif key == "WaitForChild" or key == "GetService" then
				return function(_, name)
					return node(path .. "/" .. name)
				end
			end
			return node(path .. "/" .. key)
		end,
	})
end

-- Random numbers with a seed. Not the same numbers as Roblox gives for that seed, but just as even.
local Random = {}
Random.__index = Random
function Random.new(seed: number?)
	return setmetatable({ state = bit32.band(seed or math.random(0, 2 ^ 31 - 1), 0xFFFFFFFF) }, Random)
end
local function mul(a: number, b: number): number -- 32-bit multiply
	return bit32.band(bit32.lshift(bit32.band(bit32.rshift(a, 16) * b, 0xFFFF), 16) + bit32.band(a, 0xFFFF) * b, 0xFFFFFFFF)
end
function Random.unit(self: any): number -- mulberry32
	self.state = bit32.band(self.state + 0x6D2B79F5, 0xFFFFFFFF)
	local t = self.state
	t = mul(bit32.bxor(t, bit32.rshift(t, 15)), bit32.bor(t, 1))
	t = bit32.bxor(t, bit32.band(t + mul(bit32.bxor(t, bit32.rshift(t, 7)), bit32.bor(t, 61)), 0xFFFFFFFF))
	return bit32.bxor(t, bit32.rshift(t, 14)) / 2 ^ 32
end
function Random.NextNumber(self: any, low: number?, high: number?): number
	local a = low or 0
	return a + self:unit() * ((high or 1) - a)
end
function Random.NextInteger(self: any, low: number, high: number): number
	return low + math.floor(self:unit() * (high - low + 1))
end

local loaded: { [string]: any } = {}
function load(file: string, script: any): any
	if loaded[file] == nil then
		local run = luau.load(fs.readFile(file), {
			debugName = file,
			codegenEnabled = true,
			environment = {
				game = node("game"),
				script = script,
				task = task,
				Random = Random,
				Color3 = roblox.Color3,
				Vector2 = roblox.Vector2,
				Vector3 = roblox.Vector3,
				Enum = roblox.Enum,
				require = function(target: any)
					if type(target) == "string" then -- tests/dailies.luau uses file paths
						target = node("game/ReplicatedStorage/Shared/" .. string.match(target, "^%.%./src/shared/(.+)$"))
					end
					return load(fileOf(target.path) or error(target.path .. " is not a game file this loader knows"), target)
				end,
			},
		})
		loaded[file] = run() or true
	end
	return loaded[file]
end

return function(file: string): any
	return load(file, node("game/" .. file))
end

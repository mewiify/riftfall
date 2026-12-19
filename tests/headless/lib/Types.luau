-- Roblox value types Lune doesn't have: TweenInfo, DateTime, Content, Random (seeded), RaycastParams.
local Types = {}

local function typed(name: string, methods: { [string]: any }?): any
	local mt = { __type = name }
	mt.__index = methods or {}
	mt.__tostring = function(v)
		return name
	end
	return mt
end

-- TweenInfo.new(time, easingStyle, easingDirection, repeatCount, reverses, delayTime)
local TweenInfoMeta = typed("TweenInfo")
Types.TweenInfo = {
	new = function(time: number?, style: any?, direction: any?, repeatCount: number?, reverses: boolean?, delayTime: number?)
		return setmetatable({
			Time = time or 1,
			EasingStyle = style,
			EasingDirection = direction,
			RepeatCount = repeatCount or 0,
			Reverses = reverses or false,
			DelayTime = delayTime or 0,
		}, TweenInfoMeta)
	end,
}

-- Content: a reference to an image or other asset (Content.fromObject(editableImage), Content.fromUri(...)).
local ContentMeta = typed("Content")
Types.Content = {
	none = setmetatable({ SourceType = "None" }, ContentMeta),
	fromUri = function(uri: string)
		return setmetatable({ SourceType = "Uri", Uri = uri }, ContentMeta)
	end,
	fromAssetId = function(id: number)
		return setmetatable({ SourceType = "Uri", Uri = "rbxassetid://" .. tostring(id) }, ContentMeta)
	end,
	fromObject = function(object: any)
		return setmetatable({ SourceType = "Object", Object = object }, ContentMeta)
	end,
}

-- DateTime on the fake clock. `clock()` gives the world's current Unix time in seconds.
function Types.makeDateTime(clock: () -> number): any
	local methods = {}
	local meta = typed("DateTime", methods)
	local function make(ms: number)
		return setmetatable({ UnixTimestampMillis = ms, UnixTimestamp = math.floor(ms / 1000) }, meta)
	end
	function methods.ToIsoDate(self: any): string
		return os.date("!%Y-%m-%dT%H:%M:%SZ", self.UnixTimestamp) :: string
	end
	function methods.ToUniversalTime(self: any): any
		local t = os.date("!*t", self.UnixTimestamp) :: any
		return { Year = t.year, Month = t.month, Day = t.day, Hour = t.hour, Minute = t.min, Second = t.sec, Millisecond = self.UnixTimestampMillis % 1000 }
	end
	methods.ToLocalTime = methods.ToUniversalTime
	function methods.FormatUniversalTime(self: any, format: string, _locale: string?): string
		return os.date("!%Y-%m-%d %H:%M:%S", self.UnixTimestamp) :: string
	end
	methods.FormatLocalTime = methods.FormatUniversalTime
	return {
		now = function()
			return make(math.floor(clock() * 1000))
		end,
		fromUnixTimestamp = function(t: number)
			return make(t * 1000)
		end,
		fromUnixTimestampMillis = function(ms: number)
			return make(ms)
		end,
		fromUniversalTime = function(y: number?, mo: number?, d: number?, h: number?, mi: number?, s: number?, ms: number?)
			local t = os.time({ year = y or 1970, month = mo or 1, day = d or 1, hour = h or 0, min = mi or 0, sec = s or 0, isdst = false } :: any)
			-- os.time reads the table as local time; correct to UTC
			local utc = os.time(os.date("!*t", t) :: any)
			return make((t + (t - utc)) * 1000 + (ms or 0))
		end,
		fromIsoDate = function(iso: string)
			local y, mo, d, h, mi, s = string.match(iso, "(%d+)-(%d+)-(%d+)T(%d+):(%d+):(%d+)")
			if not y then
				return nil
			end
			local t = os.time({ year = tonumber(y), month = tonumber(mo), day = tonumber(d), hour = tonumber(h), min = tonumber(mi), sec = tonumber(s), isdst = false } :: any)
			local utc = os.time(os.date("!*t", t) :: any)
			return make((t + (t - utc)) * 1000)
		end,
	}
end

-- Seeded Random (mulberry32). Not the numbers Roblox gives for a seed, but just as even, and the same every run.
local RandomMethods = {}
local RandomMeta = typed("Random", RandomMethods)
local function mul(a: number, b: number): number
	return bit32.band(bit32.lshift(bit32.band(bit32.rshift(a, 16) * b, 0xFFFF), 16) + bit32.band(a, 0xFFFF) * b, 0xFFFFFFFF)
end
function RandomMethods.unit(self: any): number
	self.state = bit32.band(self.state + 0x6D2B79F5, 0xFFFFFFFF)
	local t = self.state
	t = mul(bit32.bxor(t, bit32.rshift(t, 15)), bit32.bor(t, 1))
	t = bit32.bxor(t, bit32.band(t + mul(bit32.bxor(t, bit32.rshift(t, 7)), bit32.bor(t, 61)), 0xFFFFFFFF))
	return bit32.bxor(t, bit32.rshift(t, 14)) / 2 ^ 32
end
function RandomMethods.NextNumber(self: any, low: number?, high: number?): number
	local a = low or 0
	return a + self:unit() * ((high or 1) - a)
end
function RandomMethods.NextInteger(self: any, low: number, high: number): number
	return low + math.floor(self:unit() * (high - low + 1))
end
function RandomMethods.Shuffle(self: any, list: { any })
	for i = #list, 2, -1 do
		local j = self:NextInteger(1, i)
		list[i], list[j] = list[j], list[i]
	end
end
function RandomMethods.Clone(self: any): any
	return setmetatable({ state = self.state }, RandomMeta)
end

-- seedSource gives a fresh seed for Random.new() with no seed, so unseeded runs still repeat exactly.
function Types.makeRandom(seedSource: () -> number): any
	return {
		new = function(seed: number?)
			local s = if seed then math.floor(seed) else seedSource()
			return setmetatable({ state = bit32.band(s % 2 ^ 32, 0xFFFFFFFF) }, RandomMeta)
		end,
	}
end

local ParamsMeta = typed("RaycastParams")
Types.RaycastParams = {
	new = function()
		return setmetatable({ FilterDescendantsInstances = {}, IgnoreWater = false, RespectCanCollide = false }, ParamsMeta)
	end,
}
local OverlapMeta = typed("OverlapParams")
Types.OverlapParams = {
	new = function()
		return setmetatable({ FilterDescendantsInstances = {}, MaxParts = 0 }, OverlapMeta)
	end,
}

-- typeof that also knows the fake game's own types (Instance, RBXScriptSignal, TweenInfo...).
function Types.typeof(value: any): string
	if type(value) == "table" then
		local mt = getmetatable(value)
		if type(mt) == "table" and type(mt.__type) == "string" then
			return mt.__type
		end
	end
	return typeof(value)
end

return Types

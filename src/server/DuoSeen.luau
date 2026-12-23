--!strict
-- The Duo partner-lock records ("when was this player last here, and who are they locked with"), kept in
-- one data store key per player. DuoBoard.getSeen/setSeen use this.
-- Audit fix (2026-12-19): every Duo invite or queue tap used to read and write the data store, so a cheat
-- script could use up the server's data store budget and slow down everyone's saves. Now:
--   * reads are cached for READ_SECONDS (and a failed read for FAIL_SECONDS), shared between requests;
--   * a record is only written again when the partner changed or the last write is REWRITE_SECONDS old;
--   * a failed read gives no answer (nil) instead of an old copy from this server, so a store outage
--     can never end a valid partner lock.
-- Pure Luau: the store calls come in as functions, so tests/security.luau can check it in Lune.

local StoreCache = require(script.Parent:WaitForChild("StoreCache"))

local DuoSeen = {}
DuoSeen.__index = DuoSeen

DuoSeen.READ_SECONDS = 60
DuoSeen.FAIL_SECONDS = 15
DuoSeen.REWRITE_SECONDS = 10 * 60 -- the lock ends after days away, so this is plenty precise

export type Record = { at: number, partner: number }
-- read/write may yield and may throw; nil io means "no data store" (Studio with API access off).
export type IO = { read: (userId: number) -> any, write: (userId: number, record: Record) -> () }

function DuoSeen.new(io: IO?, clock: (() -> number)?, time: (() -> number)?)
	return setmetatable({
		io = io,
		time = time or os.time,
		cache = StoreCache.new(DuoSeen.READ_SECONDS, DuoSeen.FAIL_SECONDS, clock),
		memory = {} :: { [number]: Record },
		calls = 0,
	}, DuoSeen)
end

local function clean(record: any): Record?
	if typeof(record) == "table" and typeof(record.at) == "number" and record.at == record.at then
		return { at = record.at, partner = tonumber(record.partner) or 0 }
	end
	return nil
end

local function tidy(self: any)
	self.calls += 1
	if self.calls % 200 == 0 then
		self.cache:prune()
	end
end

-- The player's last record, or nil when there is none or it couldn't be read (then nothing should change).
-- The second result is true when the read worked, so (nil, true) means "there is no record" (for example,
-- the player's data was erased) and (nil, false) means "don't know".
function DuoSeen.get(self: any, userId: number): (Record?, boolean)
	tidy(self)
	local io = self.io
	if not io then
		local record = self.memory[userId]
		return record, record ~= nil -- this server's memory only: a missing record means "don't know"
	end
	local ok, record = self.cache:get(userId, function()
		return true, clean(io.read(userId))
	end)
	if ok then
		return record, true
	end
	return nil, false
end

-- Records that the player is here now and who they are locked with (0 = nobody).
function DuoSeen.set(self: any, userId: number, partnerId: number)
	tidy(self)
	local record = { at = self.time(), partner = partnerId }
	local io = self.io
	if not io then
		self.memory[userId] = record
		return
	end
	local hit, ok, cached = self.cache:peek(userId)
	if hit and ok and cached and cached.partner == partnerId and record.at - cached.at < DuoSeen.REWRITE_SECONDS then
		return -- nothing new to say
	end
	local wrote = pcall(io.write, userId, record)
	if wrote then
		self.cache:set(userId, record)
	end
end

return DuoSeen

-- Keeps right to erasure (src/server/DataErasure.luau) in step with the game's stores: the names and keys it
-- deletes must still be the ones the game writes, and a new store anywhere in src/server fails this check
-- until DataErasure.luau handles it (then add the file below). Part of `lune run tests/lune/rules`.
local fs = require("@lune/fs")

-- Each file that opens a store, and text it must still contain for DataErasure.luau to be right.
local KNOWN = {
	["src/server/PlayerData.luau"] = { 'ProfileStore.New("RiftfallPlayers_v1"', '"User_" ..' }, -- "User_" .. UserId, inline or in keyOf (PR 205)
	["src/server/DuoBoard.luau"] = {
		'GetOrderedDataStore("RiftfallDuo_S" .. season)',
		'GetDataStore("RiftfallDuoPartner_S" .. season)',
		'GetDataStore("RiftfallDuoSeen_v1")',
		'"u" .. userId',
		"tostring(player.UserId)",
	},
	["src/server/WeeklyBoard.luau"] = { 'GetOrderedDataStore("RiftfallWeekly_W" .. week)', "tostring(player.UserId)" },
	["src/server/SocialStores.luau"] = {
		'"RiftfallSocial_v1"',
		'"RiftfallGuilds_v1"',
		'"RiftfallGuildNames_v1"',
		'"RiftfallPresence_v1"',
		'"RiftfallGuildChat_v1"',
		'"RiftfallGuildIndex_v1"',
		'"S_" .. userId',
		'"G_" .. id',
		"string.lower(name)",
	},
	-- Matchmaking queues: entries last seconds and only while the player is online, and erasure needs them offline.
	["src/server/DuoQueue.luau"] = {},
	["src/server/EchoQueue.luau"] = {},
	["src/server/DataErasure.luau"] = {},
	["src/server/DataErasureLive.luau"] = {},
}

-- Files from open PRs whose stores DataErasure.luau already handles. Each is checked once it is in src/server
-- (and, with `when`, once the file has that text); move it into KNOWN after its PR merges.
-- PR 206 (friends and guild boards): BoardService opens the stores, SocialBoards names them. The guild board
-- only holds guild totals, so only the Tower score is erased.
-- PR 184 (Duo rejoin): BattleService opens the rejoin note map, DuoReturn keys it by user ID.
-- PR 182 (parties, Earl): SocialStores gains the party map, keyed "U_<userId>" and "I_<userId>".
local LATER: { [string]: { when: string?, texts: { string } } } = {
	["src/server/BoardService.server.luau"] = { texts = {} },
	["src/server/SocialBoards.luau"] = {
		texts = { '"RiftfallTower_S"', '"RiftfallGuildBoard_S"', '"RiftfallGuildBoardName_S"', "tostring(userId)" },
	},
	["src/server/SocialStores.luau"] = {
		when = "RiftfallParty_v1",
		texts = { '"RiftfallParty_v1"', 'local key = kind .. "_" .. id' },
	},
	["src/server/BattleService.server.luau"] = { when = "RiftfallDuoReturn_v1", texts = { 'GetHashMap("RiftfallDuoReturn_v1")' } },
	["src/server/DuoReturn.luau"] = { texts = { "tostring(userId)" } },
}
for path, entry in LATER do
	if fs.isFile(path) and (entry.when == nil or string.find(fs.readFile(path), entry.when, 1, true)) then
		local texts = table.clone(KNOWN[path] or {}) -- a file already known keeps its own checks too
		for _, text in entry.texts do
			table.insert(texts, text)
		end
		KNOWN[path] = texts
	end
end

local function walk(folder: string, found: { string })
	for _, name in fs.readDir(folder) do
		local path = folder .. "/" .. name
		if fs.isDir(path) then
			if name ~= "Packages" then
				walk(path, found)
			end
		elseif string.match(name, "%.luau$") then
			table.insert(found, path)
		end
	end
end

local files = {}
walk("src/server", files)
for _, path in files do
	local source = fs.readFile(path)
	local opensStore = string.find(source, "DataStoreService", 1, true)
		or string.find(source, "MemoryStoreService", 1, true)
		or string.find(source, "ProfileStore.New", 1, true)
	if opensStore then
		assert(KNOWN[path], path .. " opens a store that right to erasure doesn't know: handle it in src/server/DataErasure.luau, then list it in tests/lune/erasure_stores.luau")
	end
	for _, text in KNOWN[path] or {} do
		assert(string.find(source, text, 1, true), `{path} no longer has {text}: update src/server/DataErasure.luau to match`)
	end
end
for path in KNOWN do
	assert(fs.isFile(path), path .. " is gone: update src/server/DataErasure.luau and tests/lune/erasure_stores.luau")
end

-- DataErasure.luau itself must use the same names.
local erasure = fs.readFile("src/server/DataErasure.luau")
for _, name in { "RiftfallPlayers_v1", "RiftfallDuo_S", "RiftfallDuoPartner_S", "RiftfallDuoSeen_v1", "RiftfallTower_S", "RiftfallWeekly_W", "RiftfallSocial_v1", "RiftfallGuilds_v1", "RiftfallGuildNames_v1", "RiftfallPresence_v1", "RiftfallGuildChat_v1", "RiftfallGuildIndex_v1", "RiftfallDuoReturn_v1" } do
	assert(string.find(erasure, '"' .. name .. '"', 1, true), "DataErasure.luau should name " .. name)
end
print("Data erasure store list checks passed")

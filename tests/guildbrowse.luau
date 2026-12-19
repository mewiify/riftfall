-- Checks for src/shared/Social/GuildBrowse.luau, the guild browse list refresh (Update 1). Run: lune run tests/lune/rules
local GuildBrowse = require("../src/shared/Social/GuildBrowse")

local fails = 0
local function check(name: string, ok: boolean)
	if not ok then
		fails += 1
		print("FAIL " .. name)
	end
end

local fresh = GuildBrowse.FRESH_SECONDS
check("never fetched is stale", GuildBrowse.stale(nil, 0))
check("just fetched is fresh", not GuildBrowse.stale(100, 100))
check("still fresh", not GuildBrowse.stale(100, 100 + fresh - 0.1))
check("old list is stale", GuildBrowse.stale(100, 100 + fresh))
check("refresh is not too often", fresh >= 10)

local open, closed = { id = "g1", open = true }, { id = "g2", open = false }
local text, kind = GuildBrowse.joinButton(open, nil)
check("open guild", text == "Join" and kind == "join")
text, kind = GuildBrowse.joinButton(closed, nil)
check("closed guild", text == "Ask to join" and kind == "ask")
text, kind = GuildBrowse.joinButton(closed, "g2")
check("waiting on this guild", text == "Asked" and kind == "asked")
text, kind = GuildBrowse.joinButton(closed, "g1")
check("waiting on another guild", text == "Ask to join" and kind == "ask")
-- The same guild after its leader opened it: the refreshed list says Join
text = GuildBrowse.joinButton({ id = "g2", open = true }, nil)
check("guild that turned open", text == "Join")
check("missing open flag means ask", (GuildBrowse.joinButton({ id = "g3" }, nil)) == "Ask to join")

if fails > 0 then
	error(fails .. " guild browse checks failed")
end
print("guild browse: all checks passed")

--!strict
-- The guild browse list on the Guild tab (Update 1: list refresh). The client keeps the last list it got and asks
-- again once it is older than FRESH_SECONDS, after the player asks to join, and when the window opens, so a guild
-- that turned open or closed no longer shows the old "Ask to join". No Roblox services in here, so Lune can test it.

local GuildBrowse = {}

GuildBrowse.FRESH_SECONDS = 30 -- a list older than this is fetched again the next time the tab draws
GuildBrowse.RETRIES = 6 -- tries while another social request is still running
GuildBrowse.RETRY_WAIT = 0.5 -- seconds between those tries

-- Whether a list fetched at `fetchedAt` (os.clock seconds, nil = never) should be fetched again at `now`.
function GuildBrowse.stale(fetchedAt: number?, now: number): boolean
	return fetchedAt == nil or now - fetchedAt >= GuildBrowse.FRESH_SECONDS
end

-- The join button for one guild in the list: its text and which kind it is ("asked", "join" or "ask").
-- appliedTo: the guild id the player is waiting on, if any.
function GuildBrowse.joinButton(guild: { id: string, open: boolean? }, appliedTo: string?): (string, string)
	if appliedTo ~= nil and appliedTo == guild.id then
		return "Asked", "asked"
	elseif guild.open then
		return "Join", "join"
	end
	return "Ask to join", "ask"
end

return GuildBrowse

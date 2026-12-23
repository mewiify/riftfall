--!strict
-- The "Now" page of News (plan task: news): current events and known problems, from the live config
-- on the Creator Hub (Configs page), so the team can change them without a game update.
--
-- Add a key "news" of type JSON, for example:
--   { "events": [ { "title": "Winter Tower", "text": "Climb the winter floors for Snowflakes.",
--                   "starts": "2026-12-20", "ends": "2026-12-31" } ],
--     "known": [ "Summon sounds ignore the volume slider. A fix is coming." ] }
-- starts and ends are UTC days and both optional; an event shows from its first day through its last.
-- Up to MAX_EVENTS events and MAX_KNOWN problems show; longer text is cut. Anything malformed is skipped.
-- The seasonal event that is running (Shared/Events) is listed first by itself, so it needs no entry here.
-- Pure rules, so tests can check them. LiveConfigService.server.luau sends the config, NewsUI cleans and shows it.
-- Player-facing text written here needs the same OK as any other text.

local LiveNews = {}

LiveNews.KEY = "news"
LiveNews.MAX_EVENTS = 6
LiveNews.MAX_KNOWN = 6
LiveNews.TITLE_LENGTH = 40
LiveNews.TEXT_LENGTH = 200
LiveNews.KNOWN_LENGTH = 160

export type Event = { title: string, text: string, ends: string? }
export type News = { events: { Event }, known: { string } }

local function day(value: any): string?
	if type(value) ~= "string" then
		return nil
	end
	local y, m, d = string.match(value, "^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
	if not y or tonumber(m) < 1 or tonumber(m) > 12 or tonumber(d) < 1 or tonumber(d) > 31 then
		return nil
	end
	return value
end

-- One line of plain text: no control characters or rich-text tags, spaces tidied, cut to `limit`.
local function tidy(value: any, limit: number): string?
	if type(value) ~= "string" then
		return nil
	end
	local s = string.gsub(value, "[%c]", " ")
	s = string.gsub(s, "<[^>]*>", "")
	s = string.gsub(s, "%s+", " ")
	s = string.match(s, "^%s*(.-)%s*$") or ""
	if s == "" then
		return nil
	end
	if utf8.len(s) and (utf8.len(s) :: number) > limit then
		s = string.sub(s, 1, (utf8.offset(s, limit) or (limit + 1)) - 1)
		s = (string.match(s, "^(.*%S)") or s) .. "..."
	end
	return s
end

-- What to show at time `now` (seconds, UTC) from whatever the live config holds. Never errors.
function LiveNews.clean(raw: any, now: number): News
	local out: News = { events = {}, known = {} }
	if type(raw) ~= "table" then
		return out
	end
	local today = os.date("!%Y-%m-%d", now) :: string
	if type(raw.events) == "table" then
		for _, e in raw.events do
			if #out.events >= LiveNews.MAX_EVENTS then
				break
			end
			if type(e) == "table" then
				local title = tidy(e.title, LiveNews.TITLE_LENGTH)
				local text = tidy(e.text, LiveNews.TEXT_LENGTH) or ""
				local starts, ends = day(e.starts), day(e.ends)
				local badDate = (e.starts ~= nil and not starts) or (e.ends ~= nil and not ends)
				local live = (not starts or today >= starts) and (not ends or today <= ends)
				if title and live and not badDate then
					table.insert(out.events, { title = title, text = text, ends = ends })
				end
			end
		end
	end
	if type(raw.known) == "table" then
		for _, k in raw.known do
			if #out.known >= LiveNews.MAX_KNOWN then
				break
			end
			local text = tidy(k, LiveNews.KNOWN_LENGTH)
			if text then
				table.insert(out.known, text)
			end
		end
	end
	return out
end

-- Puts the running seasonal event first, in the words its own screens use. If the team wrote an entry that names its
-- tower or banner in the title, that one is shown instead. The end day is the player's own (local time).
function LiveNews.withRunning(news: News, event: any): News -- event: an Events.Event, or nil
	if not event then
		return news
	end
	for _, e in news.events do
		if string.find(e.title, event.tower.name, 1, true) or string.find(e.title, event.banner.name, 1, true) then
			return news
		end
	end
	local events = table.clone(news.events)
	table.insert(events, 1, {
		title = `{event.tower.name} and {event.banner.name}`,
		text = `{event.tower.text} {event.banner.text}`,
		ends = if event.finish then os.date("%Y-%m-%d", event.finish - 1) :: string else nil,
	})
	if #events > LiveNews.MAX_EVENTS then
		table.remove(events)
	end
	return { events = events, known = news.known }
end

local MONTHS = { "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December" }

-- "2026-12-31" -> "Ends December 31".
function LiveNews.endsText(ends: string?): string?
	local d = day(ends)
	if not d then
		return nil
	end
	local _, m, dd = string.match(d, "^(%d+)%-(%d+)%-(%d+)$")
	return string.format("Ends %s %d", MONTHS[tonumber(m) :: number], tonumber(dd) :: number)
end

return LiveNews

-- Checks for src/shared/Progression/LiveNews.luau (News "Now" page from live config). Run: lune run tests/lune/rules
local LiveNews = require("../src/shared/Progression/LiveNews")

local fails = 0
local function check(name: string, ok: boolean)
	if not ok then
		fails += 1
		print("FAIL " .. name)
	end
end

local DEC20 = 1797724800 -- 2026-12-20 00:00 UTC
local function at(daysLater: number): number
	return DEC20 + daysLater * 86400 + 3600
end
check("clock", os.date("!%Y-%m-%d", at(0)) == "2026-12-20")

local sample = {
	events = {
		{ title = "Winter Tower", text = "Climb the winter floors.", starts = "2026-12-20", ends = "2026-12-31" },
		{ title = "Later event", text = "Not yet.", starts = "2027-01-05" },
		{ title = "Old event", text = "Gone.", ends = "2026-12-01" },
		{ title = "No dates", text = "Always on." },
	},
	known = { "Summon sounds ignore the volume slider.", "", 42 },
}

-- Date windows: first day and last day both count
local now = LiveNews.clean(sample, at(0))
check("events now", #now.events == 2 and now.events[1].title == "Winter Tower" and now.events[2].title == "No dates")
check("last day", #LiveNews.clean(sample, at(11)).events == 2)
check("after end", #LiveNews.clean(sample, at(12)).events == 1)
check("starts later", LiveNews.clean(sample, at(16)).events[1].title == "Later event")
check("not before start", LiveNews.clean(sample, at(15)).events[1].title == "No dates")
check("ends kept", now.events[1].ends == "2026-12-31")

-- Known problems: empty and non-text lines skipped
check("known", #now.known == 1 and now.known[1] == "Summon sounds ignore the volume slider.")

-- Junk never errors and shows nothing
for _, junk in { nil, 5, "text", true, {}, { events = "x", known = "y" }, { events = { 5, { text = "no title" } } } } do
	local n = LiveNews.clean(junk, at(0))
	check("junk " .. tostring(junk), #n.events == 0 and #n.known == 0)
end
-- Bad dates hide the event rather than show it forever
check("bad date", #LiveNews.clean({ events = { { title = "X", ends = "31/12/2026" } } }, at(0)).events == 0)
check("bad month", #LiveNews.clean({ events = { { title = "X", starts = "2026-13-01" } } }, at(0)).events == 0)

-- Text is tidied: tags, control characters and extra spaces go; long text is cut
local messy = LiveNews.clean({ events = { { title = "  <b>Big</b>\n  sale  ", text = string.rep("a", 500) } }, known = { "line\tone" } }, at(0))
check("tags", messy.events[1].title == "Big sale")
check("cut", #messy.events[1].text <= LiveNews.TEXT_LENGTH + 3 and messy.events[1].text:sub(-3) == "...")
check("tabs", messy.known[1] == "line one")
local long = LiveNews.clean({ events = { { title = string.rep("Long title ", 10) } } }, at(0)).events[1].title
check("title cut", utf8.len(long) <= LiveNews.TITLE_LENGTH + 3)

-- Caps on how many show
local many = { events = {}, known = {} }
for i = 1, 20 do
	table.insert(many.events, { title = "E" .. i })
	table.insert(many.known, "K" .. i)
end
local capped = LiveNews.clean(many, at(0))
check("event cap", #capped.events == LiveNews.MAX_EVENTS)
check("known cap", #capped.known == LiveNews.MAX_KNOWN)

-- End date text
check("ends text", LiveNews.endsText("2026-12-31") == "Ends December 31")
check("ends text jan", LiveNews.endsText("2027-01-05") == "Ends January 5")
check("ends text nil", LiveNews.endsText(nil) == nil and LiveNews.endsText("soon") == nil)

assert(fails == 0, fails .. " live news check(s) failed")
print("live news: all checks passed")

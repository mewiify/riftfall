--!strict
-- The "NEW" tag on heroes added in the latest update (Update 1). Fill LIST with the hero ids an update adds and
-- SINCE with the time the update goes live; the tag then shows for DAYS days (Gabr, 2026-12-19: on the unit
-- tiles, the summon screen and the unit card, for 2 weeks). Nothing is saved per player: everyone sees the tag
-- until it ends. Heroes from the game's release never get the tag, even if listed (Gabr, 2026-12-19: "the new tag
-- shouldnt be on release units ... only for any units that are on update 1"). No Roblox services in here, so Lune
-- can test it.

local NewHeroes = {}

NewHeroes.LIST = {} :: { string } -- hero ids from the latest update; empty until the Update 1 heroes are picked
NewHeroes.SINCE = nil :: number? -- UTC seconds when the update goes live; tests/newheroes.luau asks for it once LIST is filled
NewHeroes.DAYS = 14 -- how long the tag shows after SINCE

-- Every hero the game launches with. These never show NEW. A hero added before launch goes here too.
NewHeroes.RELEASE = {
	"Acrobat", "Alchemist", "Baker", "Beekeeper", "Bellringer", "Brawler", "Brewer", "Conductor", "Drummer", "Duelist",
	"Falconer", "FrostKnight", "Guard", "Herbalist", "IceFisher", "Lamplighter", "Lancer", "Mason", "Puppeteer", "Pyre",
	"Riftwalker", "Skater", "Sniper", "SnowglobeKeeper", "Stoker", "StormCaller", "Timekeeper", "Tracker", "Warden",
} :: { string }

-- When the tag goes away (UTC seconds), or nil while SINCE is not set.
function NewHeroes.ends(): number?
	return if NewHeroes.SINCE then NewHeroes.SINCE + NewHeroes.DAYS * 86400 else nil
end

-- Whether a hero shows the NEW tag at this time (UTC seconds). With SINCE unset a listed hero always shows it,
-- so the tag can be tried in Studio by filling LIST alone.
function NewHeroes.isNew(id: string, now: number): boolean
	if not table.find(NewHeroes.LIST, id) or table.find(NewHeroes.RELEASE, id) then
		return false
	end
	local since, ends = NewHeroes.SINCE, NewHeroes.ends()
	if since == nil or ends == nil then
		return true
	end
	return now >= since and now < ends
end

return NewHeroes

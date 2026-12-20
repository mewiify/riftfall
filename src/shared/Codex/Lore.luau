--!strict
-- Codex text: the Laws of Moments, the Leftover notes and the launch combos.
-- Laws and notes are Earl's approved story (vault 04 World/Story/Story Bible.md, sections 2 and 9).
-- Combo names and rules are the launch Combo Codex in the Game Blueprint, approved by Earl 2026-12-17.
-- Don't reword them here.

export type Law = { title: string, text: string }
export type Combo = { name: string, hero: string, setup: string, payoff: string }

local Lore = {}

-- The game only ever shows six laws. The page keeps an empty seventh slot on purpose.
Lore.LAWS = {
	{ title = "A moment can be lifted out of time, but it never stops wanting to happen.", text = "" },
	{ title = "A moment for a moment.", text = "Whoever lifts a moment pays with one of their own, and the moment chooses which." },
	{ title = "A freed moment falls.", text = "The Rift is the deepest place there is to fall." },
	{ title = "The Rift is drawn to change.", text = "It pulls people out of their hinge moments, in any world and at any time." },
	{ title = "Nothing happens by luck.", text = "Same cause, same result." },
	{ title = "A moment can be held, but holding costs the holder.", text = "No one can hold a moment forever." },
}
Lore.LAW_SLOTS = 7

-- Written by the Herbalist, who can feel the moment inside each Stray. Keyed by enemy id.
-- The Grunts are not Strays but human sellswords hired by the Grey Men (Earl, 2026-12-18).
Lore.LEFTOVERS = {
	Grunt = "Not Strays. People. Their pockets are full of grey coins, and each coin feels like somebody else's happy afternoon.",
	Slinger = "A boy skipping stones. He got to six.",
	Brute = "Somebody carrying a piano up a hill for a friend.",
	Mender = "A father bandaging a knee. 'There. All better.'",
	Shieldbearer = "Someone holding a door shut in a storm so the others could sleep.",
	Spitter = "A sister spitting cherry pits at her brother. She won.",
	Lurker = "Hide-and-seek. Nobody came to find them.",
	Boss = "Too many moments packed into one. It hurts to touch.",
	ClockBoss = "There's a child in this one. I can hear him counting.",
}
-- The order enemies appear on the page.
Lore.ENEMY_ORDER = { "Grunt", "Slinger", "Brute", "Mender", "Shieldbearer", "Spitter", "Lurker", "Boss", "ClockBoss" }

-- One setup plus one payoff. Any hero who can supply the setup counts.
Lore.COMBOS = {
	{ name = "Kindling", hero = "Stoker", setup = "Another hero Burns the target", payoff = "Stoker's double damage" },
	{ name = "Set It Off", hero = "Pyre", setup = "Another hero adds Burn", payoff = "Pyre's Detonate" },
	{ name = "Cold Snap", hero = "IceFisher", setup = "Another hero Chills an enemy", payoff = "The Chill runs out and Ice Fisher Marks it" },
	{ name = "Shatter", hero = "FrostKnight", setup = "Another hero Chills the target", payoff = "Frost Knight's front-row damage" },
	{ name = "On the Trail", hero = "Falconer", setup = "Another hero Marks the target", payoff = "Falconer's bonus damage" },
	{ name = "One More", hero = "Sniper", setup = "Another hero Marks the target", payoff = "Sniper defeats it and acts again" },
	{ name = "Outbreak", hero = "Beekeeper", setup = "Another hero Poisons an enemy", payoff = "The Poison hurts it and Beekeeper heals an ally" },
	{ name = "Bad Medicine", hero = "Alchemist", setup = "Another hero adds Poison", payoff = "Alchemist's Catalyst" },
	{ name = "Solid Ground", hero = "Mason", setup = "Another hero Shields Mason", payoff = "Mason's bonus damage" },
	{ name = "Safe Challenge", hero = "Duelist", setup = "Another hero Shields Duelist", payoff = "Duelist strikes back through the Shield" },
	{ name = "Spillover", hero = "Lamplighter", setup = "Another hero heals past full", payoff = "Lamplighter's Shield" },
	{ name = "Live Wire", hero = "StormCaller", setup = "Two enemies carry debuffs", payoff = "Storm Caller's lightning" },
	{ name = "Pass It On", hero = "Puppeteer", setup = "The target carries another hero's effect", payoff = "Puppeteer copies it" },
	{ name = "Piled High", hero = "Riftwalker", setup = "Six debuffs are on the enemy team", payoff = "Riftwalker attacks" },
	{ name = "Second Verse", hero = "Conductor", setup = "An ally uses an ability", payoff = "Conductor repeats it" },
	{ name = "Comeback", hero = "Brawler", setup = "Timekeeper saves Brawler", payoff = "Brawler attacks while badly hurt" },
}
Lore.COMBO_GEMS = 60 -- paid once, the first time a combo is found (Earl: 25 on 2026-12-17, 60 in the gem rework 2026-12-18)

-- Battle events name a Codex combo by its exact name: { type = "codex", combo = "Set It Off", ... }.
local byName: { [string]: Combo } = {}
for _, combo in Lore.COMBOS do
	byName[combo.name] = combo
end
function Lore.combo(name: string): Combo?
	return byName[name]
end

return Lore

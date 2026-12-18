--!strict
-- First-time tips (Earl, 2026-12-18: "any time someone discovers a new mechanic that isn't self explanatory
-- it gives a pop up that explains it"). Each tip shows once per player, the first time its mechanic comes up.
-- The server keeps the list of tips a player has seen (TipsService), so it only accepts ids from this list.
-- Client: Tips.luau draws the pop-up, TipsWatcher.client.luau decides when each one comes up.
--
-- Keep the words plain and short: one idea per tip, three short sentences at most.
-- Effect tips use the effect's own text from Combat/Effects, so numbers never disagree with the rules.

local Effects = require(script.Parent.Parent.Combat.Effects)
local Config = require(script.Parent.Config)
local Tower = require(script.Parent.Tower)
local BossChallenge = require(script.Parent.BossChallenge)
local Expeditions = require(script.Parent.Expeditions)
local DuoTower = require(script.Parent.DuoTower)

export type Tip = {
	title: string,
	text: string,
	icon: string?, -- an InterfaceArt key, when there is a fitting one
	color: Color3?, -- title color; effects use their own color
}

local Tips = {}

local coreLevels = {}
for level in Config.CoreLevels do
	table.insert(coreLevels, level)
end
table.sort(coreLevels)
local coreLevelText = table.concat(coreLevels, " and ")

Tips.LIST = {
	-- Battle basics. The guided first battle teaches turns, abilities, Burn, Shield and combos; a player who
	-- skipped it gets these tips in their next fights instead.
	turnOrder = {
		title = "Who goes next",
		text = "Faster units act first. The turn bar shows who acts next, so you can plan ahead.",
		icon = "Speed",
	},
	rows = {
		title = "Front and back rows",
		text = "Enemies hit your front row first. Your back row is safe until the front row falls, unless an enemy says otherwise. Put tough heroes in front.",
		icon = "Units",
	},
	abilities = {
		title = "Abilities",
		text = "On a hero's turn, tap a ready ability or Attack. Each ability has its own cooldown, and a hero uses one per turn. Auto picks for you.",
		icon = "Auto",
	},
	combo = {
		title = "Combos",
		text = "Some effects power up other heroes' attacks, like a big hit on a Burning enemy. Each new combo you find goes in the Codex and pays gems once.",
	},
	roundLimit = {
		title = "Out of time",
		text = "A fight that runs too long counts as a loss. If you keep running out of time, bring heroes who hit harder.",
	},
	-- Hub screens, the first time each one opens.
	units = {
		title = "Leveling and stars",
		text = string.format(
			"Spend gold to level a hero up; going past level%s %s also costs Rift Cores. A copy of a hero you already own raises its stars, up to %d, and each star makes it %d%% stronger.",
			if #coreLevels > 1 then "s" else "",
			coreLevelText,
			Config.MaxStars,
			math.round(Config.StarStatBonus * 100)
		),
		icon = "LevelUp",
	},
	summon = {
		title = "Summoning",
		text = string.format(
			"Summons cost gems. Rarer heroes are harder to get, but pity guarantees one: an Epic within %d summons, a Legendary within %d and a Mythic within %d. A hero you already own comes as a copy, which raises its stars.",
			Config.Pity.Epic,
			Config.Pity.Legendary,
			Config.Pity.Mythic
		),
		icon = "SummonTen",
	},
	tower = {
		title = "The Tower",
		text = string.format(
			"Climb floor by floor with your Tower team. Every %dth floor adds a rule that changes the fight, with a tip on how to beat it. Each 4-week season you start again from floor 1, and floors pay gems again.",
			Tower.RULE_EVERY
		),
		icon = "Tower",
	},
	boss = {
		title = "Boss challenge",
		text = string.format(
			"One very hard boss you can fight again and again. Each win has a tiny chance to drop a %s shard, and %d shards unlock the hero. Turn on Replay to keep fighting by itself.",
			BossChallenge.SHARD_HERO,
			BossChallenge.SHARDS_NEEDED
		),
		icon = "BossChallenge",
	},
	duo = {
		title = "Duo Tower",
		text = string.format(
			"Climb with a partner, 5 heroes each, against bigger groups. On your hero's turn you pick its move, and Auto picks after %d seconds. You and your partner stay together for the 4-week season.",
			DuoTower.TURN_SECONDS
		),
		icon = "DuoTower",
	},
	expeditions = {
		title = "Expeditions",
		text = string.format(
			"Send %d heroes on a timed mission from today's board. The more of a mission's asks your heroes meet, the more it pays. Heroes on a mission can still fight everywhere else.",
			Expeditions.TEAM_SIZE
		),
		icon = "Expeditions",
	},
	weekly = {
		title = "Weekly challenge",
		text = "One fight a week with two Tower rules. Win in as few rounds as you can to climb the board. Rewards are paid when the week ends.",
	},
	winter = {
		title = "Winter Tower",
		text = "An event tower that gets hard fast. A loss ends the run, but you keep every bell you earned. Spend bells on the Christmas banner for event heroes.",
	},
	afk = {
		title = "Rewards while you're away",
		text = string.format(
			"Your heroes keep winning your best stage while you're away or in menus, a bit slower than you would. Rewards pile up for up to %d hours, so come back to claim them.",
			Config.AfkCapSeconds // 3600
		),
		icon = "Rewards",
	},
} :: { [string]: Tip }

-- One tip per battle effect, written from the effect's rules text.
local EFFECT_LEAD = {
	Burn = "This unit is on fire.",
	Poison = "This unit is Poisoned.",
	Regen = "This unit is healing over time.",
	Chill = "This unit is Chilled.",
	Frozen = "This unit is Frozen.",
	Rally = "This unit is fired up.",
	Shield = "This unit has a Shield.",
	Taunt = "This unit is Taunting.",
	Mark = "This unit is Marked.",
}
-- Rally's rules text names a turn count, but some heroes give longer Rally, so its tip says it plainly.
local EFFECT_TEXT = {
	Rally = string.format("Deals %d%% more damage for a few turns.", math.round(Effects.RALLY_BONUS * 100)),
}
for name, info in Effects.Info do
	Tips.LIST["effect" .. name] = {
		title = info.name,
		text = (EFFECT_LEAD[name] or "") .. " " .. (EFFECT_TEXT[name] or info.text),
		color = info.color,
	}
end

-- Battle event types (BattleEngine) -> the effect tip they bring up.
Tips.EFFECT_EVENTS = {
	burnApplied = "effectBurn",
	poisonApplied = "effectPoison",
	regenGain = "effectRegen",
	chillApplied = "effectChill",
	frozen = "effectFrozen",
	skipped = "effectFrozen",
	rallyGain = "effectRally",
	shieldGain = "effectShield",
	taunt = "effectTaunt",
	marked = "effectMark",
} :: { [string]: string }

-- Hub screens (HubUI's current panel) -> their tip.
Tips.PANELS = {
	units = "units",
	summon = "summon",
	tower = "tower",
	boss = "boss",
	duo = "duo",
	expeditions = "expeditions",
	weekly = "weekly",
	winter = "winter",
} :: { [string]: string }

-- What the guided first battle already teaches. Winning it marks these as seen.
Tips.TAUGHT_BY_TUTORIAL = { "turnOrder", "abilities", "effectBurn", "effectShield", "combo" }

function Tips.valid(id: any): boolean
	return typeof(id) == "string" and Tips.LIST[id] ~= nil
end

function Tips.count(): number
	local n = 0
	for _ in Tips.LIST do
		n += 1
	end
	return n
end

return Tips

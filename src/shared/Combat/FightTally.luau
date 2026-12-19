--!strict
-- A short tally of the fight on screen, for the results screen: the Codex combos the player's team
-- landed, the biggest single hit on the team, and which hero fell first. It only reads the battle
-- messages the server already sends (HubUI passes each one to FightTally.track; shared only so the rule tests can load it), so it never changes a fight.

export type Tally = {
	combos: { [string]: number }, -- Codex combo name -> times the player's team landed it
	bigHit: { by: string, target: string, amount: number, maxHp: number }?, -- the hardest hit on the team
	firstFall: { name: string, row: string?, by: string?, round: number, enemiesDown: number }?, -- the first hero lost
}

type Unit = { name: string, side: string, row: string?, maxHp: number }

local FightTally = {}

local units: { [string]: Unit } = {}
local round = 0
local enemiesDown = 0
local lastHit: { [string]: string } = {} -- unit id -> name of who hit it last
local tally: Tally = { combos = {} }

local function readState(state: any)
	if type(state) ~= "table" then
		return
	end
	round = tonumber(state.round) or round
	for _, u in state.units or {} do
		units[u.id] = { name = u.name, side = u.side, row = u.row, maxHp = u.maxHp }
	end
end

-- The player's side: units from the snapshot, or ids that start with "P" (as Codex.luau counts them).
local function mine(id: any): boolean
	local u = units[id]
	if u then
		return u.side == "P"
	end
	return type(id) == "string" and string.sub(id, 1, 1) == "P"
end

function FightTally.track(message: { [string]: any })
	if message.type == "start" then
		units, round, enemiesDown, lastHit = {}, 0, 0, {}
		tally = { combos = {} }
	end
	readState(message.state) -- before the events, so a hero who just joined has a name
	for _, event in message.events or {} do
		local kind = event.type
		if kind == "codex" and type(event.combo) == "string" and mine(event.source) then
			tally.combos[event.combo] = (tally.combos[event.combo] or 0) + 1
		elseif kind == "damage" then
			local by, target = units[event.source], units[event.target]
			if by and target then
				lastHit[event.target] = by.name
				local amount = tonumber(event.amount) or 0
				if target.side == "P" and by.side ~= "P" and amount > (if tally.bigHit then tally.bigHit.amount else 0) then
					tally.bigHit = { by = by.name, target = target.name, amount = amount, maxHp = target.maxHp }
				end
			end
		elseif kind == "defeat" then
			local target = units[event.target]
			if target and target.side == "P" then
				if not tally.firstFall then
					tally.firstFall = { name = target.name, row = target.row, by = lastHit[event.target], round = round, enemiesDown = enemiesDown }
				end
			elseif target then
				enemiesDown += 1
			end
		end
	end
end

-- The tally of the newest fight.
function FightTally.get(): Tally
	return tally
end

-- "Kindling x3, Frostbite x1", most first; nil when no combo happened.
function FightTally.comboText(combos: { [string]: number }): string?
	local names = {}
	for name in combos do
		table.insert(names, name)
	end
	if #names == 0 then
		return nil
	end
	table.sort(names, function(a, b)
		if combos[a] ~= combos[b] then
			return combos[a] > combos[b]
		end
		return a < b
	end)
	for i, name in names do
		names[i] = name .. " x" .. combos[name]
	end
	return table.concat(names, ", ")
end

return FightTally

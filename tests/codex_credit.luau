-- Codex combos pay only the player whose hero landed them (audit, 2026-12-19).
-- Runs with the other rule tests: `lune run tests/lune/rules`. An error means a check broke.

local Server = game:GetService("ServerScriptService"):WaitForChild("Server")
local CodexCredit = require(Server:WaitForChild("CodexCredit"))

local function combo(source: string): any
	return { type = "codex", combo = "Kindling", source = source }
end

-- Solo: any hero on the player's side.
assert(CodexCredit.mine(combo("P2"), nil))
assert(not CodexCredit.mine(combo("E1"), nil))
assert(not CodexCredit.mine({ type = "codex" }, nil), "no source, no credit")
assert(not CodexCredit.mine("junk", nil))

-- Duo: both players' heroes are on side P; owner says whose.
local duo = {
	units = {
		{ id = "P1", side = "P", owner = 1 },
		{ id = "P2", side = "P", owner = 1 },
		{ id = "P3", side = "P", owner = 2 },
		{ id = "P4", side = "P", owner = 2 },
		{ id = "E1", side = "E", owner = 1 },
	},
}
local host, guest = CodexCredit.unitsOf(duo, "P", 1), CodexCredit.unitsOf(duo, "P", 2)
assert(CodexCredit.mine(combo("P1"), host) and not CodexCredit.mine(combo("P1"), guest), "host's combo pays the host only")
assert(CodexCredit.mine(combo("P4"), guest) and not CodexCredit.mine(combo("P4"), host), "guest's combo pays the guest only")
assert(not CodexCredit.mine(combo("E1"), host) and not CodexCredit.mine(combo("E1"), guest))

-- Echo: player 1 is side P, player 2 side E (units without an owner count as owner 1).
local echo = { units = { { id = "P1", side = "P" }, { id = "E1", side = "E" } } }
local a, b = CodexCredit.unitsOf(echo, "P", 1), CodexCredit.unitsOf(echo, "E", 1)
assert(CodexCredit.mine(combo("P1"), a) and not CodexCredit.mine(combo("P1"), b), "player 2 isn't paid for player 1's combo")
assert(CodexCredit.mine(combo("E1"), b) and not CodexCredit.mine(combo("E1"), a))

print("codex credit checks passed")

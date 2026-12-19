-- The screen check: the real LocalScripts run as a player (a brand-new one, then one past the tutorial), every
-- screen script loads, and then every visible button gets tapped for a while. Any script error, a property or
-- method that doesn't exist on Roblox, or a wait for a part of the screen that never appears fails the check.
local ROUNDS = 6

local function tapAround(t, u, client, label)
	local seed = 7
	local function nextInt(n) -- the same "random" order on every run
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed % n + 1
	end
	local tapped, seen = 0, {}
	for round = 1, ROUNDS do
		local buttons = client:buttons()
		for i = #buttons, 2, -1 do -- shuffle, so every run taps in the same random order
			local j = nextInt(i)
			buttons[i], buttons[j] = buttons[j], buttons[i]
		end
		for _, button in buttons do
			if button.Parent and client.connected and client.visible(button) then
				local before = #u.scheduler.errors
				local ok, err = pcall(client.tap, client, button)
				tapped += 1
				seen[button:GetFullName()] = true
				u:advance(0.5)
				if not ok then
					t.check(false, `{label}: tapping {button:GetFullName()} broke the test: {err}`)
				elseif #u.scheduler.errors > before then
					t.check(false, `{label}: tapping {button:GetFullName()} caused a script error (below)`)
				end
			end
		end
		u:advance(2)
		local _ = round
	end
	local distinct = 0
	for _ in seen do
		distinct += 1
	end
	t.note(`{label}: {tapped} taps on {distinct} different buttons`)
end

local function veteran(u, server, userId, name)
	local p = server:join(u:account(userId, name))
	u:advance(5)
	local data = server:module("ServerScriptService.Server.PlayerData").get(p.player)
	data.tutorialDone = true
	data.stage = math.max(data.stage, 12)
	data.xp = math.max(data.xp, 5000)
	data.gold += 100000
	data.gems += 5000
	p:leave()
	u:advance(10)
	return server:join(u:account(userId))
end

return {
	name = "screens: every screen script loads and every button can be tapped",
	run = function(t)
		local u = t.universe()
		local server = u:server()
		u:advance(30)

		local new = server:join(u:account(8008, "Finn"))
		t.check(new:loadScreens() > 0, "no screen scripts ran")
		u:advance(15)
		t.check(#new:buttons() > 0, "a new player sees no buttons")
		tapAround(t, u, new, "new player")

		local vet = veteran(u, server, 8009, "Gwen")
		vet:loadScreens()
		u:advance(15)
		t.check(#vet:buttons() > 0, "a returning player sees no buttons")
		tapAround(t, u, vet, "returning player")
		t.clean(u)
	end,
}

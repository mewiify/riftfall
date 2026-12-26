-- Server fixes from the December 26 audit: paid passes, purchases sent again on a join, farming after an idle move,
-- the first day's Expeditions board, offline gold shown, an emptied party, guild requests and shared Duo speed.
local Instance = require("../lib/Instance")

local function events(client: any, kind: string): { any }
	local out = {}
	for _, args in client:received("BattleEvent") do
		if typeof(args[1]) == "table" and args[1].type == kind then
			table.insert(out, args[1])
		end
	end
	return out
end

return {
	name = "Dec 26 audit: passes, purchases, farming, Expeditions, guild requests and Duo speed",
	run = function(t)
		local nextId = 8000
		local function join(u: any, server: any, name: string): (any, any)
			nextId += 1
			local client = server:join(u:account(nextId, name))
			u:advance(5)
			local data = server:module("ServerScriptService.Server.PlayerData").get(client.player)
			data.tutorialDone = true
			return client, data
		end

		-- Game passes: the purchase signal alone gives nothing, a real purchase turns the perks on.
		local u = t.universe()
		local server = u:server()
		u:advance(5)
		local Shop = server:module("ReplicatedStorage.Shared.Progression.Shop")
		Shop.Pass.gamePassId, Shop.GoldBooster.gamePassId = 771, 772
		local cheat = join(u, server, "Cheat")
		Instance.fire(server:service("MarketplaceService"), "PromptGamePassPurchaseFinished", cheat.player, 771, true)
		Instance.fire(server:service("MarketplaceService"), "PromptGamePassPurchaseFinished", cheat.player, 772, true)
		u:advance(60)
		t.check(cheat.player:GetAttribute("RiftPass") ~= true and cheat.player:GetAttribute("GoldBooster") ~= true, "a faked purchase signal gave the pass perks")
		local buyer = join(u, server, "Buyer")
		buyer:buyPass(771)
		u:advance(1)
		t.equal(buyer.player:GetAttribute("RiftPass"), true, "Rift Pass after a real purchase")
		-- Roblox answers from an old copy at first: the perks still arrive.
		local slow = join(u, server, "Slow")
		Instance.fire(server:service("MarketplaceService"), "PromptGamePassPurchaseFinished", slow.player, 772, true)
		u:advance(8)
		slow.account.passes[772] = true
		u:advance(60)
		t.equal(slow.player:GetAttribute("GoldBooster"), true, "Gold Booster once Roblox's answer catches up")

		-- A purchase Roblox sends again while the save is still loading.
		local pack = Shop.Packs[1]
		pack.productId = 9000201
		u.products[pack.productId] = { name = pack.name, price = pack.robux }
		local early = server:join(u:account(8900, "Early"))
		t.equal(early:deliver({ PlayerId = 8900, PlaceIdWherePurchased = server.placeId, PurchaseId = "early-1", ProductId = pack.productId, CurrencyType = "Robux", CurrencySpent = 1 }),
			"PurchaseGranted", "a receipt delivered as the player joins")
		t.clean(u)

		-- Expeditions: no board before they unlock, so the first one pays by the stage reached.
		u = t.universe()
		server = u:server()
		u:advance(5)
		local newbie, data = join(u, server, "Newbie")
		local _, hub = newbie:invoke("HubRequest", "get")
		t.equal(#hub.view.expeditions.board, 0, "missions before Expeditions unlock")
		data.stage = 12
		u:advance(1)
		_, hub = newbie:invoke("HubRequest", "get")
		t.equal(#hub.view.expeditions.board, 3, "missions after the unlock")
		t.check(hub.view.expeditions.board[3].cores > 0, "the first board was made for stage 1")

		-- Offline gold: shown with the same bonuses it is paid with.
		data.lastOfflineClaim = os.time() - 40000
		newbie.player:SetAttribute("GoldBooster", true)
		u:advance(1)
		data.lastOfflineClaim -= 7200
		_, hub = newbie:invoke("HubRequest", "get")
		local before = data.gold
		local _, claim = newbie:invoke("HubRequest", "claimOffline")
		t.check(claim.ok and claim.result.gold > 0, "nothing to collect: " .. tostring(claim.message))
		t.check(math.abs((data.gold - before) - hub.view.offline.gold) <= 2, `offline gold shown {hub.view.offline.gold}, paid {data.gold - before}`)

		-- The party is emptied during the pause between two farmed fights: the hub is told no fight is coming.
		for _, hero in data.heroes do
			hero.level = 500
		end
		newbie:fire("BattleAction", "setAuto", true)
		newbie:fire("BattleAction", "setCampaignAuto", "replay")
		newbie:fire("BattleAction", "start", 1)
		for _ = 1, 400 do
			u:advance(0.5)
			if #events(newbie, "end") > 0 then
				break
			end
		end
		data.team = { Front = {}, Back = {} }
		local stops = #events(newbie, "replayStopped")
		u:advance(20)
		t.equal(#events(newbie, "replayStopped") - stops, 1, "stop messages after the party was emptied")
		t.clean(u)

		-- Farming at 3x keeps 3x for a Rift Pass owner, and survives a move from a server where the hub never opened.
		u = t.universe()
		server = u:server()
		u:advance(5)
		local gus, gusData = join(u, server, "Gus")
		gusData.stage = 25
		gusData.shop = { pass = true }
		gus.player:SetAttribute("RiftPass", true)
		for _, hero in gusData.heroes do
			hero.level = 500
		end
		gus:fire("BattleAction", "ready")
		gus:fire("BattleAction", "setSpeed", 3)
		gus:fire("BattleAction", "setCampaignAuto", "replay")
		gus:fire("BattleAction", "setAuto", true)
		gus:fire("BattleAction", "start", 2)
		u:advance(2)
		gus:fire("BattleAction", "idle", true)
		u:advance(120)
		local there = gus.movedTo
		if t.check(there ~= nil, "Gus was not moved while farming") then
			u:advance(13 * 60 + 30) -- the hub never says it is ready here
			there:fire("BattleAction", "idle", true)
			u:advance(10)
			local third = there.movedTo
			if t.check(third ~= nil, "Gus was not moved on") then
				u:advance(10)
				third:fire("BattleAction", "ready")
				u:advance(3)
				local autos, starts = events(third, "auto"), events(third, "start")
				t.equal(starts[1] and starts[1].fight, 2, "stage farmed after two moves")
				t.equal(autos[#autos] and autos[#autos].speed, 3, "speed after two moves")
			end
		end
		t.clean(u)

		-- Guild requests: a full guild doesn't lose them, and old ones run out.
		u = t.universe()
		server = u:server()
		u:advance(5)
		local Social = server:module("ReplicatedStorage.Shared.Social.Social")
		local function ask(client: any, action: string, arg: any?): any
			u:advance(2)
			local ran, reply = client:invoke("SocialRequest", action, arg)
			assert(ran, tostring(reply))
			return reply
		end
		local lead, leadData = join(u, server, "Lead")
		leadData.xp = 1000000
		local made = ask(lead, "createGuild", { name = "Closed Door", open = false })
		if t.check(made.ok, "guild not created: " .. tostring(made.message)) then
			local guild = made.state.guild
			local fan = join(u, server, "Fan")
			t.check(ask(fan, "joinGuild", guild.id).ok, "Fan could not ask to join")
			local max = Social.GuildMaxMembers
			Social.GuildMaxMembers = 1
			local refused = ask(lead, "acceptMember", fan.player.UserId)
			t.check(not refused.ok, "a full guild accepted a member")
			Social.GuildMaxMembers = max
			t.equal(ask(fan, "state").result.appliedTo, guild.id, "Fan's own request after a failed accept")
			local keep = Social.GuildRequestDays
			Social.GuildRequestDays = 0
			t.equal(#ask(lead, "state").result.guild.requests, 0, "requests shown after they ran out")
			t.equal(ask(fan, "state").result.appliedTo, nil, "the Asked button after the request ran out")
			Social.GuildRequestDays = keep
			t.check(ask(lead, "acceptMember", fan.player.UserId).ok, "the kept request could not be accepted")
		end
		t.clean(u)

		-- Duo: either player's speed button changes the shared fight. A pair from last season gets its lock back.
		u = t.universe()
		server = u:server()
		u:advance(5)
		server:module("ReplicatedStorage.Shared.Progression.DuoTower").TURN_SECONDS = 3000
		local ann, annData = join(u, server, "Ann")
		local ben, benData = join(u, server, "Ben")
		annData.stage, benData.stage = 10, 10
		ann:fire("BattleAction", "duoInvite", ben.player.UserId)
		u:advance(1)
		ben:fire("BattleAction", "duoAnswer", { userId = ann.player.UserId, accept = true })
		u:advance(1)
		annData.duoSeason.partnerId, benData.duoSeason.partnerId = 0, 0 -- as after a season reset
		ann:fire("BattleAction", "startDuo")
		u:advance(1)
		t.equal(annData.duoSeason.partnerId, ben.player.UserId, "Ann's partner lock after the reset")
		ben:fire("BattleAction", "setSpeed", 2)
		local function speed(client: any): number?
			local list = events(client, "auto")
			return list[#list] and list[#list].speed
		end
		t.equal(speed(ann), 2, "the host's speed after the partner changed it")
		ann:fire("BattleAction", "setSpeed", 3)
		t.equal(speed(ben), 1, "3x wraps to 1x in Duo")
		t.clean(u)
	end,
}

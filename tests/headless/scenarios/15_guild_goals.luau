-- The Guild tab's weekly goals: the state shows them, a member who helped collects once, and one who didn't can't.

return {
	name = "guild weekly goals show in the Guild tab and pay each helper once",
	run = function(t)
		local u = t.universe()
		local server = u:server()
		u:advance(5)
		local Goals = server:module("ReplicatedStorage.Shared.Social.GuildGoals")
		local function join(id: number, name: string): any
			local client = server:join(u:account(id, name))
			u:advance(5)
			local data = server:module("ServerScriptService.Server.PlayerData").get(client.player)
			data.tutorialDone = true
			data.xp = 1000000 -- past the guild level
			return client
		end
		local function ask(client: any, action: string, arg: any?): any
			u:advance(2)
			local ran, reply = client:invoke("SocialRequest", action, arg)
			assert(ran, tostring(reply))
			return reply
		end
		local alice, bob = join(4001, "Alice"), join(4002, "Bob")
		t.check(ask(alice, "state").result.goals == nil, "goals shown without a guild")

		local made = ask(alice, "createGuild", { name = "Goal Getters", open = true })
		t.check(made.ok, "guild not created: " .. tostring(made.message))
		local guild = made.state.guild
		local joined = ask(bob, "joinGuild", guild.id)
		t.check(joined.ok, "Bob could not join: " .. tostring(joined.message))

		local goals = ask(alice, "state").result.goals
		if not t.check(goals ~= nil and #goals.goals == Goals.GOALS_PER_WEEK, "the state has no weekly goals") then
			return
		end
		local goal = goals.goals[1]
		t.check(goal.progress == 0 and not goal.canClaim and not goals.hasClaim, "a new goal is not empty")
		t.check(not ask(alice, "claimGuildGoal", goal.id).ok, "an unfinished goal was collected")

		-- Alice finishes it alone. It shows at once, before the play is written.
		server:module("ServerScriptService.Server.GuildGoals").record(alice.player, Goals.byId[goal.id].stat, goal.goal)
		local seen = ask(alice, "state").result
		t.check(seen.goals.goals[1].canClaim and seen.goals.hasClaim, "a finished goal has no Collect button")

		local paid = ask(alice, "claimGuildGoal", goal.id)
		t.check(paid.ok, "could not collect: " .. tostring(paid.message))
		t.check(paid.state.coins == seen.coins + Goals.REWARD_COINS, "wrong coins: " .. tostring(paid.state.coins))
		t.check(paid.state.goals.goals[1].claimed and not paid.state.goals.hasClaim, "the row still offers the coins")
		t.check(not ask(alice, "claimGuildGoal", goal.id).ok, "collected twice")

		local his = ask(bob, "state").result.goals.goals[1]
		t.check(his.done and not his.canClaim, "Bob can collect a goal he didn't help with")
		t.check(not ask(bob, "claimGuildGoal", goal.id).ok, "Bob collected a goal he didn't help with")
	end,
}

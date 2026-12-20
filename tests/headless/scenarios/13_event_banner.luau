-- The event banner follows the event's own dates and unlock, like the event tower does.
return {
	name = "event banner opens and closes with its event",
	run = function(t)
		local u = t.universe()
		local server = u:server()
		u:advance(5)
		local client = server:join(u:account(1301, "Ivy"))
		u:advance(5)
		local PlayerData = server:module("ServerScriptService.Server.PlayerData")
		local event = server:module("ReplicatedStorage.Shared.Events").shown(u:clock())
		local data = PlayerData.get(client.player)
		data.tutorialDone, data.stage, data.campaignDone = true, 60, true
		local save = PlayerData.eventSave(data, event)
		save.bells = 1000

		local _, closed = client:invoke("HubRequest", "winterSummon", 1)
		t.equal(closed.ok, false, "a pull while the event is closed")
		t.equal(save.bells, 1000, "currency after the refused pull")

		event.start, event.finish = u:clock() - 60, u:clock() + 86400
		u:advance(5)
		local _, open = client:invoke("HubRequest", "winterSummon", 1)
		t.check(open.ok, "a pull while the event is open: " .. tostring(open.message))
		t.equal(save.bells, 900, "currency after one pull")
		t.clean(u)
	end,
}

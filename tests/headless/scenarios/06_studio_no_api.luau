-- Studio with "Enable Studio Access to API Services" off: saves can't be reached, but the game still loads and a
-- player can play on throwaway data instead of getting stuck on a loading screen.
return {
	name = "Studio without API access still plays",
	run = function(t)
		local u = t.universe({ studio = true, apiAccess = false })
		local server = u:server()
		u:advance(30)
		local dev = server:join(u:account(5005, "Dev"))
		u:advance(10)
		local ok, reply = dev:invoke("HubRequest", "get")
		t.check(ok and reply and reply.ok, "the player never loaded in Studio without API access: " .. tostring(reply and reply.message or reply))
		t.clean(u, { allowErrors = { "403" } })
	end,
}

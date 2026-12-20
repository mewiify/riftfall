-- Every server script starts with no errors and nothing left waiting forever, live and in Studio.
return {
	name = "server boots (live and Studio)",
	run = function(t)
		for _, studio in { false, true } do
			local u = t.universe({ studio = studio })
			local server = u:server()
			u:advance(30)
			t.check(next(server:remotes()) ~= nil, "no remotes were made")
			t.clean(u)
		end
	end,
}

--!strict
-- Caps how often one player may call a remote, so a cheat script can't flood the server.
-- `allow(player)` is false once the player made `max` calls in the current `window` seconds.

local Players = game:GetService("Players")

local RateLimit = {}

function RateLimit.new(max: number, window: number): (Player) -> boolean
	local counts: { [Player]: { start: number, n: number } } = {}
	Players.PlayerRemoving:Connect(function(player)
		counts[player] = nil
	end)
	return function(player: Player): boolean
		local now = os.clock()
		local c = counts[player]
		if not c or now - c.start >= window then
			c = { start = now, n = 0 }
			counts[player] = c
		end
		c.n += 1
		return c.n <= max
	end
end

return RateLimit

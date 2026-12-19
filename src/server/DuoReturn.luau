--!strict
-- Asks a player who dropped out of a Duo fight if they want to go back to it (Gabr picked "ask first", 2026-12-18).
-- Roblox may put them in another server, so a short-lived note in MemoryStore says where their fight runs. It is
-- written when they leave and deleted when the fight ends; nothing goes into the save. The note only says where to
-- go: DuoFight in that server decides who gets a seat.

local DuoFight = require(script.Parent.DuoFight)

local DuoReturn = {}

local NOTE_SECONDS = 3600 -- only matters if the fight's server crashes and can't delete the note itself

export type Note = { job: string, vip: string? } -- vip = the private server's id, if the fight is in one

export type Session = DuoFight.Session & {
	rejoinAsk: string?, -- nil = not looked yet, "asked" = waiting for their answer, "done"
}

export type Deps = {
	map: any?, -- MemoryStore hash map of notes by UserId; nil where servers can't be changed (Studio)
	here: Note,
	teleport: (Player, Note) -> boolean, -- false if the player is still here
	send: (Session, { [string]: any }) -> (),
}

function DuoReturn.new(deps: Deps)
	local map, send = deps.map, deps.send
	local api = {}

	-- The fight of these players ended.
	function api.over(userIds: { number })
		for _, id in userIds do
			if map then
				pcall(map.RemoveAsync, map, tostring(id))
			end
		end
	end

	-- A player left in the middle of their Duo fight.
	function api.left(userId: number)
		if map then
			pcall(map.SetAsync, map, tostring(userId), deps.here, NOTE_SECONDS)
			if not DuoFight.hasSeat(userId) then
				api.over({ userId }) -- the fight ended while the note was being written
			end
		end
	end

	local function find(userId: number): Note?
		local ok, note = pcall(function()
			return if map then map:GetAsync(tostring(userId)) else nil
		end)
		return if ok and typeof(note) == "table" and typeof(note.job) == "string" and note.job ~= deps.here.job then note else nil
	end

	local function tellOver(session: Session)
		send(session, { type = "duoNote", text = "That Duo fight is over." })
	end

	-- The player's hub has loaded. saidYes: they come from another server, where they already chose Rejoin. The client
	-- can fake that, but it only skips the question.
	function api.offer(session: Session, saidYes: boolean)
		if session.rejoinAsk then
			return
		end
		session.rejoinAsk = "done"
		if saidYes then
			if not DuoFight.rejoin(session, send :: any) then
				tellOver(session)
			end
		elseif (DuoFight.hasSeat(session.player.UserId) or find(session.player.UserId)) and not session.running then
			session.rejoinAsk = "asked"
			send(session, { type = "duoRejoin" })
		end
	end

	function api.answer(session: Session, yes: boolean)
		if session.rejoinAsk ~= "asked" or session.running then
			return
		end
		session.rejoinAsk = "done"
		if not yes or DuoFight.rejoin(session, send :: any) then
			return
		end
		session.running = true -- nothing else may start while they are on their way
		local note = find(session.player.UserId)
		local stayed = not note or not deps.teleport(session.player, note)
		session.running = false
		if not note then
			tellOver(session)
		elseif stayed then
			send(session, { type = "duoNote", text = "Couldn't reach your Duo fight." })
		end
	end

	return api
end

return DuoReturn

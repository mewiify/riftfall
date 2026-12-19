--!strict
-- The "NEW" tag on heroes added in the latest update (Update 1). Fill LIST with the hero ids an update adds and,
-- if wanted, an end time for the tag. Nothing is saved per player: everyone sees the tag until it ends.
-- No Roblox services in here, so Lune can test it.

local NewHeroes = {}

NewHeroes.LIST = {} :: { string } -- hero ids from the latest update; empty until the Update 1 heroes are picked
NewHeroes.UNTIL = nil :: number? -- UTC seconds when the tag goes away; nil keeps it until LIST is emptied

-- Whether a hero shows the NEW tag at this time (UTC seconds).
function NewHeroes.isNew(id: string, now: number): boolean
	if not table.find(NewHeroes.LIST, id) then
		return false
	end
	return NewHeroes.UNTIL == nil or now < NewHeroes.UNTIL
end

return NewHeroes

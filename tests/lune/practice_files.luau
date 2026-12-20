-- Practice fights must never reach the server, so they can't pay rewards or change a save.
-- Reads the practice files and fails if one of them talks to a remote. Run by `lune run tests/lune/rules`.
local fs = require("@lune/fs")

-- CI (rules.yml) checks out src/client/TeamBuilder for this.
local FILES = { "src/shared/Progression/Practice.luau", "src/client/TeamBuilder/PracticeFight.luau" }
local BANNED = { "FireServer", "InvokeServer", "RemoteEvent", "RemoteFunction", "Remotes", "c%.change", "DataStore" }

for _, file in FILES do
	local text = fs.readFile(file)
	for _, word in BANNED do
		if string.find(text, word) then
			error(file .. " mentions " .. word .. ": practice must stay on the player's screen")
		end
	end
end
print("Practice files make no server calls")

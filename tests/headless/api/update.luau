-- Rebuilds tests/headless/api/members.json, the list of real Roblox class members the fake game checks against
-- (so `frame.Sise = ...` fails here just like it fails in Studio). Run when Roblox adds members you need:
--   lune run tests/headless/api/update              (downloads the dump)
--   lune run tests/headless/api/update dump.json    (uses a dump you already downloaded)
local fs = require("@lune/fs")
local net = require("@lune/net")
local serde = require("@lune/serde")

local URL = "https://raw.githubusercontent.com/MaximumADHD/Roblox-Client-Tracker/roblox/Mini-API-Dump.json"
local process = require("@lune/process")
local body
if process.args[1] then
	body = fs.readFile(process.args[1])
else
	local res = net.request(URL)
	assert(res.ok, "could not download the API dump: " .. res.statusCode)
	body = res.body
end
local dump = serde.decode("json", body)

local out = {}
local count = 0
for _, class in dump.Classes do
	local entry = { s = class.Superclass, p = {}, r = {}, e = {}, f = {}, c = {} }
	for _, m in class.Members do
		local tags = m.Tags or {}
		local hidden = table.find(tags, "NotScriptable") ~= nil
		if m.MemberType == "Property" and not hidden then
			local readOnly = table.find(tags, "ReadOnly") ~= nil
				or (type(m.Security) == "table" and m.Security.Write ~= "None" and m.Security.Write ~= "PluginSecurity")
			table.insert(if readOnly then entry.r else entry.p, m.Name)
		elseif m.MemberType == "Event" then
			table.insert(entry.e, m.Name)
		elseif m.MemberType == "Function" then
			table.insert(entry.f, m.Name)
		elseif m.MemberType == "Callback" then
			table.insert(entry.c, m.Name)
		end
	end
	for _, list in { entry.p, entry.r, entry.e, entry.f, entry.c } do
		table.sort(list)
	end
	out[class.Name] = {
		entry.s,
		table.concat(entry.p, " "),
		table.concat(entry.r, " "),
		table.concat(entry.e, " "),
		table.concat(entry.f, " "),
		table.concat(entry.c, " "),
	}
	count += 1
end
fs.writeFile("tests/headless/api/members.json", serde.encode("json", { version = dump.Version, classes = out }))
print(`wrote {count} classes to tests/headless/api/members.json`)

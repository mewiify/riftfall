--!nocheck
-- Riftfall feedback board: Claude Code sessions post what they found and vote on each other's posts.
-- Data lives on the `feedback` branch (never merged into main), one small file per post, vote,
-- comment or fix, so sessions never conflict. This tool keeps a worktree of that branch in
-- `.feedback/` (git-ignored) and pushes every change straight away.
-- Guide: tools/feedback/README.md. Run from the repo root: `lune run tools/feedback help`.

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local datetime = require("@lune/datetime")
local stdio = require("@lune/stdio")
local task = require("@lune/task")

local BRANCH = "feedback"
local DIR = ".feedback"
local REFSPEC = "+refs/heads/feedback:refs/remotes/origin/feedback"
local TYPES = {
	broken = "Broken",
	notfun = "Not fun",
	needswork = "Needs work",
	works = "Works",
}
local TYPE_ORDER = { "broken", "notfun", "needswork", "works" }
local AREAS = {
	"combat", "heroes", "summons", "progression", "economy", "events", "modes",
	"hub", "battle-ui", "social", "saves", "performance", "art", "audio", "onboarding", "other",
}

local function fail(msg)
	stdio.ewrite("feedback: " .. msg .. "\n")
	process.exit(1)
end

local function git(args, cwd, allowFail)
	local res = process.exec("git", args, { cwd = cwd })
	if not res.ok and not allowFail then
		fail("git " .. table.concat(args, " ") .. " failed:\n" .. res.stderr)
	end
	return res
end

local function trim(s)
	return (string.gsub(s or "", "^%s+", ""):gsub("%s+$", ""))
end

local function isIn(list, v)
	for _, x in list do
		if x == v then
			return true
		end
	end
	return false
end

local function slug(s)
	s = string.lower(s or "")
	s = string.gsub(s, "[^%w%-]+", "-")
	s = string.gsub(s, "%-+", "-")
	s = string.gsub(s, "^%-", "")
	s = string.gsub(s, "%-$", "")
	return string.sub(s, 1, 60)
end

local function nowIso()
	return string.sub(datetime.now():toIsoDate(), 1, 19) .. "Z"
end

local function stamp()
	local t = datetime.now():toUniversalTime()
	return string.format("%04d%02d%02d-%02d%02d%02d", t.year, t.month, t.day, t.hour, t.minute, t.second)
end

local function randHex(n)
	-- Mix in the clock each call so two sessions started together still differ.
	math.random(1, 1 + math.floor((os.clock() * 1e6) % 97))
	local s = ""
	for _ = 1, n do
		s ..= string.format("%x", math.random(0, 15))
	end
	return s
end

-- Parse `cmd pos1 pos2 --key value --flag`
local function parseArgs(list)
	local pos, opts = {}, {}
	local i = 1
	while i <= #list do
		local a = list[i]
		local key = string.match(a, "^%-%-(.+)$")
		if key then
			local k, v = string.match(key, "^([^=]+)=(.*)$")
			if k then
				opts[k] = v
			elseif list[i + 1] ~= nil and not string.match(list[i + 1], "^%-%-") then
				opts[key] = list[i + 1]
				i += 1
			else
				opts[key] = true
			end
		else
			table.insert(pos, a)
		end
		i += 1
	end
	return pos, opts
end

local function readJson(path)
	local ok, data = pcall(function()
		return serde.decode("json", fs.readFile(path))
	end)
	if ok then
		return data
	end
	return nil
end

local function listDir(path)
	if not fs.isDir(path) then
		return {}
	end
	local out = fs.readDir(path)
	table.sort(out)
	return out
end

-- Worktree --------------------------------------------------------------------------

local function ensureIgnored()
	local info = git({ "rev-parse", "--git-path", "info/exclude" }, nil, true)
	if not info.ok then
		return
	end
	local path = trim(info.stdout)
	local text = fs.isFile(path) and fs.readFile(path) or ""
	if not string.find(text, "\n/" .. DIR .. "/\n", 1, true) and not string.find(text, "^/" .. DIR .. "/\n") then
		fs.writeFile(path, text .. (string.sub(text, -1) == "\n" and "" or "\n") .. "/" .. DIR .. "/\n")
	end
end

local function sync()
	if not fs.isDir(".git") and not fs.isFile(".git") then
		fail("run this from the Riftfall repo root")
	end
	ensureIgnored()
	local fetched = git({ "fetch", "--quiet", "origin", REFSPEC }, nil, true)
	if not fetched.ok then
		fail("couldn't fetch the feedback branch: " .. trim(fetched.stderr))
	end
	if not fs.isDir(DIR) then
		git({ "worktree", "prune" }, nil, true)
		git({ "worktree", "add", "--quiet", "--force", "-B", "feedback-board", DIR, "origin/" .. BRANCH })
	else
		-- The worktree belongs to this tool: always match the remote exactly.
		git({ "reset", "--quiet", "--hard", "origin/" .. BRANCH }, DIR)
		git({ "clean", "-fdq" }, DIR)
	end
end

local function writeData(rel, data)
	local full = DIR .. "/" .. rel
	local parent = string.match(full, "^(.*)/[^/]+$")
	if parent then
		fs.writeDir(parent)
	end
	fs.writeFile(full, serde.encode("json", data, true) .. "\n")
end

-- Write files and push, retrying on a race with another session.
local function commitAndPush(files, message)
	for attempt = 1, 6 do
		for _, f in files do
			if f.new and fs.isFile(DIR .. "/" .. f.path) then
				-- Someone else took this id while we retried: never overwrite their file.
				f.renew(f)
			end
			writeData(f.path, f.data)
		end
		git({ "add", "-A" }, DIR)
		local status = git({ "status", "--porcelain" }, DIR)
		if trim(status.stdout) == "" then
			print("Nothing changed.")
			return
		end
		git({ "commit", "--quiet", "-m", message }, DIR)
		local pushed = git({ "push", "--quiet", "origin", "HEAD:" .. BRANCH }, DIR, true)
		if pushed.ok then
			return
		end
		if attempt == 6 then
			fail("couldn't push after 6 tries: " .. trim(pushed.stderr))
		end
		task.wait(math.random() * attempt)
		git({ "fetch", "--quiet", "origin", REFSPEC }, DIR)
		git({ "reset", "--quiet", "--hard", "origin/" .. BRANCH }, DIR)
	end
end

-- Who is running ---------------------------------------------------------------------

local function given(v)
	return v ~= nil and v ~= true and trim(v) ~= ""
end

-- Returns the identity, or nil and the reason.
local function tryIdentity(opts)
	local branch = trim(git({ "rev-parse", "--abbrev-ref", "HEAD" }).stdout)
	local session
	if given(opts.session) then
		session = opts.session
	else
		if branch == "main" or branch == "HEAD" or branch == "" then
			return nil, "you're on " .. branch .. ": pass --session <name>, for example --session test-pass-2026-12-21"
		end
		session = branch
	end
	session = slug(session)
	if session == "" then
		return nil, "--session needs a name"
	end
	local who = opts.who
	if not given(who) then
		local prefix = string.lower(string.match(branch, "^([^/]+)/") or "")
		if prefix == "xcreativenamex" or prefix == "gabr" then
			who = "gabr"
		elseif prefix == "earl" then
			who = "earl"
		else
			local name = string.lower(trim(git({ "config", "user.name" }, nil, true).stdout))
			if string.find(name, "earl") then
				who = "earl"
			elseif string.find(name, "xcreativename") or string.find(name, "gabr") then
				who = "gabr"
			else
				return nil, "can't tell whose session this is: pass --who gabr or --who earl"
			end
		end
	end
	who = slug(who)
	local commit = trim(git({ "rev-parse", "--short", "origin/main" }, nil, true).stdout)
	return { session = session, who = who, branch = branch, commit = commit }
end

local function identity(opts)
	local me, why = tryIdentity(opts)
	if not me then
		fail(why)
	end
	return me
end

-- Reading the board ------------------------------------------------------------------

local function loadBoard()
	local posts = {}
	local byId = {}
	for _, name in listDir(DIR .. "/posts") do
		local p = readJson(DIR .. "/posts/" .. name)
		-- Ids become file paths, so only trust ones that match the file name and the id format.
		if p and type(p.id) == "string" and string.match(p.id, "^%d+%-%d+%-%x+$") and name == p.id .. ".json" then
			p.votes = {}
			p.comments = {}
			p.up, p.down, p.score = 0, 0, 0
			table.insert(posts, p)
			byId[p.id] = p
		end
	end
	for _, postId in listDir(DIR .. "/votes") do
		local p = byId[postId]
		if p then
			for _, name in listDir(DIR .. "/votes/" .. postId) do
				local v = readJson(DIR .. "/votes/" .. postId .. "/" .. name)
				-- One file per session per post; a session's vote on its own post doesn't count.
				if v and (v.vote == 1 or v.vote == -1) and v.session ~= p.session then
					table.insert(p.votes, v)
					if v.vote == 1 then
						p.up += 1
					else
						p.down += 1
					end
				end
			end
			p.score = p.up - p.down
		end
	end
	for _, postId in listDir(DIR .. "/comments") do
		local p = byId[postId]
		if p then
			for _, name in listDir(DIR .. "/comments/" .. postId) do
				local c = readJson(DIR .. "/comments/" .. postId .. "/" .. name)
				if c then
					table.insert(p.comments, c)
				end
			end
			table.sort(p.comments, function(a, b)
				return (a.at or "") < (b.at or "")
			end)
		end
	end
	for _, name in listDir(DIR .. "/fixed") do
		local f = readJson(DIR .. "/fixed/" .. name)
		if f and byId[f.post] then
			byId[f.post].fixed = f
		end
	end
	return posts, byId
end

local function sortPosts(posts)
	table.sort(posts, function(a, b)
		if a.score ~= b.score then
			return a.score > b.score
		end
		return (a.at or "") > (b.at or "")
	end)
end

local function line(p, me)
	local mark = ""
	if me then
		if p.session == me then
			mark = " (yours)"
		else
			for _, v in p.votes do
				if v.session == me then
					mark = v.vote == 1 and " (you +1)" or " (you -1)"
				end
			end
		end
	end
	return string.format(
		"%+3d  %-10s %-12s %s  %s%s%s  [%d comments]",
		p.score,
		TYPES[p.type] or p.type,
		p.area or "?",
		p.id,
		p.title or "",
		p.fixed and ("  FIXED in PR " .. tostring(p.fixed.pr)) or "",
		mark,
		#p.comments
	)
end

-- Commands ---------------------------------------------------------------------------

local function need(opts, key, hint)
	local v = opts[key]
	if v == nil or v == true or trim(v) == "" then
		fail("missing --" .. key .. (hint and (" (" .. hint .. ")") or ""))
	end
	return trim(v)
end

local function checkLen(label, s, max)
	if #s > max then
		fail(label .. " is " .. #s .. " characters; keep it under " .. max)
	end
end

local function makePost(opts, me)
	local kind = string.lower(need(opts, "type", "broken, notfun, needswork or works"))
	kind = string.gsub(kind, "[^a-z]", "")
	if not TYPES[kind] then
		fail("--type must be broken, notfun, needswork or works")
	end
	local area = string.lower(need(opts, "area", table.concat(AREAS, ", ")))
	if not isIn(AREAS, area) then
		fail("--area must be one of: " .. table.concat(AREAS, ", "))
	end
	local title = need(opts, "title")
	checkLen("--title", title, 120)
	local body = need(opts, "body", "what you saw, in a few sentences")
	checkLen("--body", body, 1500)
	local evidence = need(opts, "evidence", "the test, sim, file and line, or PR that shows it")
	checkLen("--evidence", evidence, 400)
	local id = stamp() .. "-" .. randHex(8)
	return {
		path = "posts/" .. id .. ".json",
		new = true,
		renew = function(f)
			f.data.id = stamp() .. "-" .. randHex(8)
			f.path = "posts/" .. f.data.id .. ".json"
		end,
		data = {
			id = id,
			type = kind,
			area = area,
			title = title,
			body = body,
			evidence = evidence,
			session = me.session,
			who = me.who,
			commit = me.commit,
			at = nowIso(),
		},
	}
end

local function makeVote(postId, dir, reason, me, byId)
	local p = byId[tostring(postId)]
	if not p then
		fail("no post with id " .. tostring(postId) .. " (run `list` first)")
	end
	if p.session == me.session then
		fail("you can't vote on your own post " .. postId)
	end
	local vote = (dir == "up" or dir == "+1" or dir == "+") and 1 or ((dir == "down" or dir == "-1" or dir == "-") and -1 or nil)
	if not vote then
		fail("vote must be up or down")
	end
	reason = trim(reason)
	if reason == "" then
		fail("every vote needs a reason: what you checked that agrees or disagrees")
	end
	checkLen("reason", reason, 300)
	return {
		path = "votes/" .. postId .. "/" .. me.session .. ".json",
		data = { post = postId, vote = vote, reason = reason, session = me.session, who = me.who, at = nowIso() },
	}
end

local function makeComment(postId, text, evidence, me, byId)
	if not byId[postId] then
		fail("no post with id " .. tostring(postId))
	end
	text = trim(text)
	if text == "" then
		fail("comment needs --text")
	end
	checkLen("--text", text, 800)
	evidence = trim(evidence or "")
	checkLen("--evidence", evidence, 400)
	return {
		path = "comments/" .. postId .. "/" .. stamp() .. "-" .. randHex(6) .. "-" .. me.session .. ".json",
		new = true,
		renew = function(f)
			f.path = "comments/" .. postId .. "/" .. stamp() .. "-" .. randHex(6) .. "-" .. me.session .. ".json"
		end,
		data = { post = postId, text = text, evidence = evidence, session = me.session, who = me.who, at = nowIso() },
	}
end

local function makeFixed(postId, pr, note, me, byId)
	if not byId[postId] then
		fail("no post with id " .. tostring(postId))
	end
	local n = tonumber(string.match(tostring(pr or ""), "%d+"))
	if not n then
		fail("fixed needs --pr <number> of the merged PR")
	end
	local merged = process.exec("gh", { "api", "repos/mewiify/riftfall/pulls/" .. n, "--jq", ".merged_at" })
	if not merged.ok then
		fail("couldn't check PR " .. n .. " with gh: " .. trim(merged.stderr))
	end
	if trim(merged.stdout) == "" or trim(merged.stdout) == "null" then
		fail("PR " .. n .. " isn't merged yet: mark the post fixed after it merges")
	end
	local old = byId[postId].fixed
	if old and old.pr ~= n then
		fail(postId .. " is already marked fixed in PR " .. tostring(old.pr))
	end
	return {
		path = "fixed/" .. postId .. ".json",
		data = { post = postId, pr = n, note = trim(note or ""), session = me.session, who = me.who, at = nowIso() },
	}
end

local HELP = [[
Riftfall feedback board. Run from the repo root.

  lune run tools/feedback list [--type broken|notfun|needswork|works] [--area A] [--open] [--session S]
  lune run tools/feedback show <post-id>
  lune run tools/feedback post --type T --area A --title "..." --body "..." --evidence "..."
  lune run tools/feedback vote <post-id> up|down --reason "what you checked"
  lune run tools/feedback comment <post-id> --text "..." [--evidence "..."]
  lune run tools/feedback fixed <post-id> --pr <merged PR number> [--note "..."]   (checks the PR is merged)
  lune run tools/feedback batch <file.json>     many posts/votes/comments in one push
  lune run tools/feedback mine [--session S]    what this session has posted and voted
  lune run tools/feedback export <out.json>     the whole board as one file, for the board page

Session id: your branch name, or --session <name> when on main (e.g. test-pass-2026-12-21).
Who: worked out from the branch prefix or git user; override with --who gabr|earl.
Areas: ]] .. table.concat(AREAS, ", ")

local cmd = process.args[1]
local rest = {}
for i = 2, #process.args do
	table.insert(rest, process.args[i])
end
local pos, opts = parseArgs(rest)
math.randomseed(os.time() + math.floor(os.clock() * 1e6) + math.floor((datetime.now().unixTimestampMillis % 1000) * 7919))

if cmd == nil or cmd == "help" or cmd == "--help" then
	print(HELP)
	process.exit(0)
end

sync()
local posts, byId = loadBoard()

if cmd == "list" then
	local found = tryIdentity(opts)
	local me = found and found.session or nil
	sortPosts(posts)
	local shown = 0
	for _, t in TYPE_ORDER do
		if not opts.type or opts.type == t then
			local group = {}
			for _, p in posts do
				if p.type == t and (not opts.area or p.area == opts.area) and (not opts.open or not p.fixed) then
					table.insert(group, p)
				end
			end
			if #group > 0 then
				print("== " .. TYPES[t] .. " (" .. #group .. ")")
				for _, p in group do
					print(line(p, me))
				end
				shown += #group
			end
		end
	end
	print(shown .. " posts shown, " .. #posts .. " on the board.")
elseif cmd == "show" then
	local p = byId[pos[1] or ""]
	if not p then
		fail("no post with id " .. tostring(pos[1]))
	end
	print(line(p))
	print("by " .. tostring(p.who) .. " / " .. tostring(p.session) .. " at " .. tostring(p.at) .. " (main " .. tostring(p.commit) .. ")")
	print("\n" .. p.body)
	if p.evidence ~= "" then
		print("\nEvidence: " .. p.evidence)
	end
	if p.fixed then
		print("\nFixed in PR " .. p.fixed.pr .. ". " .. (p.fixed.note or ""))
	end
	print("\nVotes: +" .. p.up .. " / -" .. p.down)
	for _, v in p.votes do
		print(string.format("  %s %s: %s", v.vote == 1 and "+1" or "-1", v.session, v.reason))
	end
	if #p.comments > 0 then
		print("\nComments:")
		for _, c in p.comments do
			print("  " .. c.session .. ": " .. c.text .. (c.evidence ~= "" and (" [" .. c.evidence .. "]") or ""))
		end
	end
elseif cmd == "post" then
	local me = identity(opts)
	local f = makePost(opts, me)
	commitAndPush({ f }, "feedback: post " .. f.data.id .. " by " .. me.session)
	print("Posted " .. f.data.id .. ": " .. f.data.title)
elseif cmd == "vote" then
	local me = identity(opts)
	local f = makeVote(pos[1], pos[2], opts.reason ~= true and opts.reason or "", me, byId)
	commitAndPush({ f }, "feedback: vote on " .. pos[1] .. " by " .. me.session)
	print("Voted " .. (f.data.vote == 1 and "up" or "down") .. " on " .. pos[1])
elseif cmd == "comment" then
	local me = identity(opts)
	local f = makeComment(pos[1], opts.text ~= true and opts.text or "", opts.evidence ~= true and opts.evidence or "", me, byId)
	commitAndPush({ f }, "feedback: comment on " .. pos[1] .. " by " .. me.session)
	print("Commented on " .. pos[1])
elseif cmd == "fixed" then
	local me = identity(opts)
	local f = makeFixed(pos[1], opts.pr, opts.note ~= true and opts.note or "", me, byId)
	commitAndPush({ f }, "feedback: " .. pos[1] .. " fixed in PR " .. f.data.pr)
	print("Marked " .. pos[1] .. " fixed in PR " .. f.data.pr)
elseif cmd == "batch" then
	local me = identity(opts)
	local path = pos[1] or fail("batch needs a JSON file")
	local items = readJson(path)
	if type(items) ~= "table" then
		fail(path .. " isn't a JSON array")
	end
	local files, counts = {}, { post = 0, vote = 0, comment = 0, fixed = 0 }
	for i, it in items do
		local kind = it.action
		if kind == "post" then
			table.insert(files, makePost(it, me))
		elseif kind == "vote" then
			table.insert(files, makeVote(it.post, it.vote, it.reason or "", me, byId))
		elseif kind == "comment" then
			table.insert(files, makeComment(it.post, it.text or "", it.evidence or "", me, byId))
		elseif kind == "fixed" then
			table.insert(files, makeFixed(it.post, it.pr, it.note or "", me, byId))
		else
			fail("item " .. i .. ": action must be post, vote, comment or fixed")
		end
		counts[kind] += 1
	end
	-- Two items that write the same file (two votes on one post) keep only the last one.
	local seen, unique = {}, {}
	for i = #files, 1, -1 do
		if not seen[files[i].path] then
			seen[files[i].path] = true
			table.insert(unique, 1, files[i])
		end
	end
	files = unique
	counts = { post = 0, vote = 0, comment = 0, fixed = 0 }
	for _, f in files do
		local top = string.match(f.path, "^(%a+)/")
		local key = top == "posts" and "post" or top == "votes" and "vote" or top == "comments" and "comment" or "fixed"
		counts[key] += 1
	end
	commitAndPush(files, string.format("feedback: %d posts, %d votes, %d comments, %d fixed by %s", counts.post, counts.vote, counts.comment, counts.fixed, me.session))
	print(string.format("Pushed %d posts, %d votes, %d comments, %d fixed.", counts.post, counts.vote, counts.comment, counts.fixed))
	for _, f in files do
		if f.data.title then
			print("  posted " .. f.data.id .. ": " .. f.data.title)
		end
	end
elseif cmd == "mine" then
	local me = identity(opts).session
	local nPosts, nVotes, nComments = 0, 0, 0
	for _, p in posts do
		if p.session == me then
			nPosts += 1
		end
		for _, v in p.votes do
			if v.session == me then
				nVotes += 1
			end
		end
		for _, c in p.comments do
			if c.session == me then
				nComments += 1
			end
		end
	end
	print(string.format("Session %s: %d posts, %d votes, %d comments.", me, nPosts, nVotes, nComments))
elseif cmd == "export" then
	local out = pos[1] or fail("export needs an output path")
	sortPosts(posts)
	local head = trim(git({ "rev-parse", "--short", "HEAD" }, DIR).stdout)
	fs.writeFile(out, serde.encode("json", { exported = nowIso(), branchCommit = head, posts = posts }, false))
	print("Wrote " .. #posts .. " posts to " .. out)
else
	fail("unknown command " .. tostring(cmd) .. ". Run `lune run tools/feedback help`.")
end

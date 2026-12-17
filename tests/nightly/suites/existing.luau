-- The rule tests that already run on every pull request (tests/lune/rules.luau), in their own process
-- so nothing they change can leak into the other suites.
return {
	run = function(t)
		local res = t.exec(t.lune, { "run", "tests/lune/rules" })
		t.check(res.ok, "tests/lune/rules passes", (res.stderr ~= "" and res.stderr or res.stdout))
		t.note("`lune run tests/lune/rules`: " .. (if res.ok then "passed" else "FAILED") .. "\n\n```\n" .. res.stdout .. (if res.ok then "" else res.stderr) .. "```")
	end,
}

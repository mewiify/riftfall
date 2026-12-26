--!strict
-- The private-test wipe (D-165): before the public beta, every private tester's save starts fresh and gets the
-- Founder Frame. Testers are listed in BetaTesters.luau, outside the saves. Nothing else is touched.
--
-- Run it from DevService (owner only): a dry run first, which only reads and reports, then the real run.
-- The real run needs the confirm words, and outside Studio it also needs ALLOW_LIVE = true below, which must
-- only be set with Earl or Gabr's OK and set back to false right after. Do not run it without that OK.
--
-- A tester who is in this server is skipped (ask them to leave first, then run again). A tester who is in
-- another server keeps playing until that server's next save, which then finds the save was replaced and
-- sends them back with "Your data was loaded on another server"; their play since the wipe is not kept.
-- Robux receipts already paid are kept, so Roblox can never pay one twice. Everything else starts new,
-- including anything bought during the private test.
--
-- Pure logic with no Roblox calls, so tests/wipe.luau can check it with a pretend save store.

local Shop = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Progression"):WaitForChild("Shop"))

local BetaWipe = {}

BetaWipe.ALLOW_LIVE = false -- the real wipe in a published game; leave false except while running it
BetaWipe.CONFIRM = "WIPE PRIVATE TEST SAVES"
BetaWipe.FRAME = "frameFounder" -- Shop.Cosmetics, source "grant"

-- What the wipe needs from the game. PlayerData.readOffline and PlayerData.freshSave in the game, fakes in tests.
export type Options = {
	testers: { any }, -- user IDs (BetaTesters)
	dryRun: boolean, -- true: read and report only
	confirm: string?, -- must be CONFIRM for a real run
	studio: boolean, -- RunService:IsStudio()
	owner: boolean, -- passed DevService's owner check
	read: (userId: number) -> any?, -- a save view with .Data and :SetAsync(), or nil if there is no save
	fresh: () -> any, -- a brand new save
	online: (userId: number) -> boolean, -- in this server now
	week: number?, -- the current Weekly Challenge week
	clearScore: ((userId: number, week: number) -> ())?, -- deletes their Weekly Challenge score for a week
}

export type Report = {
	dryRun: boolean,
	wiped: { number }, -- in a dry run: would be wiped
	skipped: { { id: any, reason: string } },
}

-- May this run go ahead? Owner only; a real run needs the confirm words, and outside Studio also ALLOW_LIVE.
function BetaWipe.check(options: Options): (boolean, string?)
	if not options.owner then
		return false, "Only the game's owner can run the wipe"
	end
	if options.dryRun then
		return true, nil
	end
	if not options.studio and BetaWipe.ALLOW_LIVE ~= true then
		return false, "The real wipe is off in a published game (BetaWipe.ALLOW_LIVE is false)"
	end
	if options.confirm ~= BetaWipe.CONFIRM then
		return false, 'Type the confirm words "' .. BetaWipe.CONFIRM .. '" to run the real wipe'
	end
	return true, nil
end

-- The save a tester gets: a brand new save that owns the Founder Frame. Robux receipts already paid are kept.
-- `week` is the current Weekly Challenge week: earlier weeks count as paid, or their old scores would pay again.
function BetaWipe.newSave(old: any, fresh: any, week: number?): any
	local shop = Shop.newSave()
	shop.owned[BetaWipe.FRAME] = true
	local oldShop = if type(old) == "table" then old.shop else nil
	if type(oldShop) == "table" and type(oldShop.receipts) == "table" then
		shop.receipts = table.clone(oldShop.receipts)
	end
	if week then
		fresh.weekly = { paid = math.max(0, week - 1) }
	end
	fresh.shop = shop -- the shop's own save entry, the same one ShopService keeps
	return fresh
end

-- Does this save look freshly wiped: owns the Founder Frame and has a new save's progress?
function BetaWipe.isWiped(data: any, fresh: any): boolean
	return type(data) == "table"
		and type(data.shop) == "table"
		and type(data.shop.owned) == "table"
		and data.shop.owned[BetaWipe.FRAME] == true
		and data.xp == fresh.xp
		and data.stage == fresh.stage
		and data.gold == fresh.gold
end

local running = false

-- Wipes (or, in a dry run, only checks) every tester's save. Returns what it did, or nil and why it did not run.
function BetaWipe.run(options: Options): (Report?, string?)
	local ok, why = BetaWipe.check(options)
	if not ok then
		return nil, why
	end
	if running then
		return nil, "A wipe is already running"
	end
	running = true
	local report: Report = { dryRun = options.dryRun, wiped = {}, skipped = {} }
	local seen: { [number]: boolean } = {}
	local done, err = pcall(function()
		for _, id in options.testers do
			if type(id) ~= "number" or id <= 0 or id % 1 ~= 0 then
				table.insert(report.skipped, { id = id, reason = "not a user ID" })
				continue
			end
			if seen[id] then
				continue
			end
			seen[id] = true
			if options.online(id) then
				table.insert(report.skipped, { id = id, reason = "in this server: ask them to leave, then run again" })
				continue
			end
			local readOk, view = pcall(options.read, id)
			if not readOk then
				table.insert(report.skipped, { id = id, reason = "could not read the save: " .. tostring(view) })
				continue
			end
			if view == nil then
				table.insert(report.skipped, { id = id, reason = "no save found (never played, or the server is closing)" })
				continue
			end
			if not options.dryRun then
				-- This week's score goes first: if that fails, the save is left alone and can be tried again.
				local clear, week = options.clearScore, options.week
				if clear and week then
					local clearOk, clearErr = pcall(function()
						clear(id, week)
					end)
					if not clearOk then
						table.insert(report.skipped, { id = id, reason = "could not clear the weekly score: " .. tostring(clearErr) })
						continue
					end
				end
				view.Data = BetaWipe.newSave(view.Data, options.fresh(), week)
				local setOk, setErr = pcall(function()
					view:SetAsync()
				end)
				if not setOk then
					table.insert(report.skipped, { id = id, reason = "could not save the wipe: " .. tostring(setErr) })
					continue
				end
				-- ProfileStore's SetAsync tries once and does not say if it failed, so read the save back.
				local backOk, back = pcall(options.read, id)
				if not backOk or back == nil or not BetaWipe.isWiped(back.Data, options.fresh()) then
					table.insert(report.skipped, { id = id, reason = "the wipe did not save (read back differs): run again" })
					continue
				end
			end
			table.insert(report.wiped, id)
		end
	end)
	running = false
	if not done then
		return nil, "The wipe stopped: " .. tostring(err)
	end
	return report, nil
end

return BetaWipe

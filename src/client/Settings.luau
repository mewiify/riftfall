--!strict
-- The player's own settings: volumes, mute, the last Auto and battle speed they chose, and accessibility
-- (text size, reduced motion, reduced effects).
-- Any client script can read them with Settings.get and listen with Settings.changed.
-- They are saved to the player's account (SettingsService.server.luau), so they follow the player
-- to any device. Until the saved values arrive, the defaults below are used.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")

local Settings = {}

Settings.DEFAULTS = {
	music = 0.5, -- 0 to 1 (Sound.luau turns this into a much quieter volume)
	effects = 0.6, -- 0 to 1
	muted = false, -- sound is on by default, in Studio too (Earl, 2026-12-18)
	auto = false, -- BattleUI
	speed = 1, -- BattleUI
	textSize = 1, -- 1 Normal, 2 Large, 3 Larger
	reducedMotion = "device", -- "device" follows the device's own Reduce Motion setting, or "on" / "off"
	reducedEffects = false, -- fewer battle and summon effects, for slower phones
}

local values: { [string]: any } = table.clone(Settings.DEFAULTS)
local changedEvent = Instance.new("BindableEvent")
-- Keys the player changed and that haven't been saved yet. Only these are sent, so a save never
-- overwrites the other saved settings with defaults (before, a failed first load did that).
local dirty: { [string]: boolean } = {}
local applyingSaved = false

-- Fires (key, value) whenever a setting changes.
Settings.changed = changedEvent.Event

function Settings.get(key: string): any
	return values[key]
end

function Settings.set(key: string, value: any)
	if Settings.DEFAULTS[key] == nil or values[key] == value then
		return
	end
	values[key] = value
	if not applyingSaved then
		dirty[key] = true
	end
	changedEvent:Fire(key, value)
end

-- True when screens should keep still: sliding pages, bouncing arrows, lunges and flights are skipped.
-- Read it at the moment of the animation, so a change applies right away.
function Settings.reducedMotion(): boolean
	local choice = values.reducedMotion
	if choice == "on" then
		return true
	elseif choice == "off" then
		return false
	end
	return GuiService.ReducedMotionEnabled
end

-- How much bigger text is drawn: 1, 1.2 or 1.4 for Normal, Large and Larger.
local TEXT_SCALES = { 1, 1.2, 1.4 }
function Settings.textScale(): number
	return TEXT_SCALES[values.textSize] or 1
end

-- The Reset button in the Settings window: sound only. Auto and speed have their own buttons.
function Settings.reset()
	for _, key in { "music", "effects", "muted" } do
		Settings.set(key, Settings.DEFAULTS[key])
	end
end

-- Saving: changes are gathered for a second, then sent in one go.
local remote: RemoteFunction? = nil
local pending = false
local function save()
	if pending or not remote then
		return
	end
	pending = true
	task.delay(1, function()
		pending = false
		local r = remote :: RemoteFunction
		local sent = {}
		for key in dirty do
			sent[key] = values[key]
		end
		if next(sent) == nil then
			return
		end
		table.clear(dirty)
		local ok, result = pcall(r.InvokeServer, r, "set", sent)
		if not ok or result ~= true then
			-- Not saved (too soon after the last save, or the save isn't loaded yet): keep the keys and retry.
			for key in sent do
				dirty[key] = true
			end
			if ok and result == false then
				save()
			end
		end
	end)
end

local loading = true
changedEvent.Event:Connect(function()
	if not loading then
		save()
	end
end)

task.spawn(function()
	local remotes = ReplicatedStorage:WaitForChild("RiftfallRemotes")
	remote = remotes:WaitForChild("SettingsRequest", 30) :: RemoteFunction?
	if remote then
		local ok, saved = false, nil
		for _ = 1, 3 do -- the save can take a while to load on a slow join
			ok, saved = pcall((remote :: RemoteFunction).InvokeServer, remote, "get")
			if ok and typeof(saved) == "table" then
				break
			end
			task.wait(5)
		end
		if ok and typeof(saved) == "table" then
			applyingSaved = true
			for key, default in Settings.DEFAULTS do
				-- A setting the player already changed on this visit keeps their new choice.
				if not dirty[key] and typeof(saved[key]) == typeof(default) then
					Settings.set(key, saved[key])
				end
			end
			applyingSaved = false
		end
	end
	loading = false
	if next(dirty) ~= nil then
		save() -- changes made while the saved values were loading
	end
end)

return Settings

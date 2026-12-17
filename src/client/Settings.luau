--!strict
-- The player's own settings: volumes, mute, and the last Auto and battle speed they chose.
-- Any client script can read them with Settings.get and listen with Settings.changed.
-- They are saved to the player's account (SettingsService.server.luau), so they follow the player
-- to any device. Until the saved values arrive, the defaults below are used.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Testing in Studio always starts muted. Mute is not loaded or saved there, so it never reaches a real account.
local IS_STUDIO = game:GetService("RunService"):IsStudio()

local Settings = {}

Settings.DEFAULTS = {
	music = 0.5, -- 0 to 1 (Sound.luau turns this into a much quieter volume)
	effects = 0.6, -- 0 to 1
	muted = IS_STUDIO,
	auto = false, -- BattleUI
	speed = 1, -- BattleUI
}

local values: { [string]: any } = table.clone(Settings.DEFAULTS)
local changedEvent = Instance.new("BindableEvent")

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
	changedEvent:Fire(key, value)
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
		local sent = table.clone(values)
		if IS_STUDIO then
			sent.muted = nil
		end
		local ok, result = pcall(r.InvokeServer, r, "set", sent)
		if ok and result == false then
			save() -- too soon after the last save: try again shortly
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
		local ok, saved = pcall((remote :: RemoteFunction).InvokeServer, remote, "get")
		if ok and typeof(saved) == "table" then
			for key, default in Settings.DEFAULTS do
				if typeof(saved[key]) == typeof(default) and not (IS_STUDIO and key == "muted") then
					Settings.set(key, saved[key])
				end
			end
		end
	end
	loading = false
end)

return Settings

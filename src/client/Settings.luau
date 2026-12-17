--!strict
-- The player's own settings: volumes, mute, text size.
-- Any client script can read them with Settings.get and listen with Settings.changed.
-- Values live for this visit only until saving them to the account is approved.

local Settings = {}

Settings.DEFAULTS = {
	music = 0.6, -- 0 to 1
	effects = 0.8, -- 0 to 1
	muted = false,
	textScale = 1, -- 1, 1.2 or 1.4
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

function Settings.reset()
	for key, value in Settings.DEFAULTS do
		Settings.set(key, value)
	end
end

return Settings

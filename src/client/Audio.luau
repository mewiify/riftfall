--!strict
-- Sound and music volume (0 to 1), changed in Settings.luau, and the looping background track.
-- shortcut: volumes last until the player leaves; keeping them needs a new save entry in PlayerData.

local SoundService = game:GetService("SoundService")
local player = game:GetService("Players").LocalPlayer

local MUSIC = "" -- asset id of the background track, like "rbxassetid://123". Empty: no track chosen yet

local Audio = {}
Audio.DEFAULTS = { Sound = 1, Music = 0.6 }

function Audio.volume(kind: string): number
	return player:GetAttribute(kind .. "Volume") or Audio.DEFAULTS[kind]
end

function Audio.setVolume(kind: string, value: number)
	player:SetAttribute(kind .. "Volume", math.clamp(value, 0, 1))
end

if MUSIC ~= "" then
	local music = Instance.new("AudioPlayer")
	music.Name = "Music"
	music.Asset = MUSIC
	music.Looping = true
	local output = Instance.new("AudioDeviceOutput", music)
	output.Player = player
	local wire = Instance.new("Wire", music)
	wire.SourceInstance = music
	wire.TargetInstance = output
	local function apply()
		music.Volume = Audio.volume("Music")
	end
	player:GetAttributeChangedSignal("MusicVolume"):Connect(apply)
	apply()
	music.Parent = SoundService
	music:Play()
end

return Audio

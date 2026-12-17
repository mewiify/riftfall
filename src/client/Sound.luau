--!strict
-- Music and sound effects for the whole game.
-- Style (Earl, 2026-12-17): cozy hub, bold battles. Calm flutes, strings and bells in menus and
-- the campaign; more driving tracks for Tower, Duo Tower and bosses; hit sounds stay light.
-- Every id below is from the Roblox Creator Store, uploaded by Roblox's licensed partners
-- (APM Music, Pro Sound Effects) or by Roblox itself, so it is free to use in our game.

local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Settings = require(script.Parent:WaitForChild("Settings"))

local Sound = {}

-- Music lists. Each list plays its tracks in a shuffled loop.
local MUSIC: { [string]: { number } } = {
	hub = { -- cozy: menus and the battle screen between fights
		1843442889, -- Fantasy Flutes
		1837134419, -- The Magical Forest
		9044525961, -- Make a Wish
		1839806394, -- Magic Land
	},
	campaign = { -- cozy but moving: campaign and tutorial fights
		1843396932, -- Irish Adventure
		1839805666, -- Adventure Begins
		113554213644551, -- Fantastic Race
	},
	bold = { -- Tower and Duo Tower
		1837222909, -- Heroic Battle
		1847839454, -- Fight A
		9042561127, -- East Epic Battle
	},
	boss = { -- boss challenges
		1842868760, -- Face Off (Underscore Version)
		1837222935, -- Heroic Battle 2
	},
}

-- Short pieces of music that play once over everything.
local STINGS: { [string]: number } = {
	victory = 1837762472, -- Victory Dance (sting a)
	defeat = 1840576383, -- Betrayal
}

-- Sound effects: id, loudness, and how much the pitch may wander so repeats don't sound copied.
local EFFECTS: { [string]: { id: number, volume: number, wander: number } } = {
	click = { id = 15675032796, volume = 0.5, wander = 0.04 }, -- Roblox UI Small Click
	swing = { id = 9126229255, volume = 0.35, wander = 0.12 }, -- fast airy whoosh
	hit = { id = 9113502506, volume = 0.55, wander = 0.12 }, -- body hit
	magic = { id = 9116394545, volume = 0.5, wander = 0.08 }, -- soft chiming magic hit
	fire = { id = 9117983605, volume = 0.45, wander = 0.1 }, -- small fire ball burst
	shield = { id = 9119074309, volume = 0.4, wander = 0.08 }, -- shield impact
	heal = { id = 9119447936, volume = 0.35, wander = 0.05 }, -- sparkle bell tree
	poison = { id = 9112752910, volume = 0.45, wander = 0.08 }, -- comic bubble bloops
	ice = { id = 9114858583, volume = 0.4, wander = 0.08 }, -- ice crackle
	buff = { id = 9126073001, volume = 0.3, wander = 0.06 }, -- sparkle ding
	coins = { id = 9113849492, volume = 0.5, wander = 0.05 }, -- coins jingle
	pop = { id = 9117841338, volume = 0.35, wander = 0.1 }, -- airy pop
}

local MUSIC_LEVEL = 0.25 -- music sits well under the effects at full slider (Earl: was far too loud)
local EFFECTS_LEVEL = 0.6 -- every effect is scaled by this as well
local FADE = 1.5

local function group(name: string): SoundGroup
	local g = SoundService:FindFirstChild(name)
	if not g then
		g = Instance.new("SoundGroup")
		g.Name = name
		g.Parent = SoundService
	end
	return g :: SoundGroup
end
local musicGroup = group("RiftfallMusic")
local effectsGroup = group("RiftfallEffects")

-- Sliders follow how loud things sound, not raw volume: half way is about a quarter of full.
local function curve(value: number): number
	return value * value
end
Sound.curve = curve

local function applyVolumes()
	local muted = Settings.get("muted")
	musicGroup.Volume = if muted then 0 else curve(Settings.get("music"))
	effectsGroup.Volume = if muted then 0 else curve(Settings.get("effects")) * EFFECTS_LEVEL
end
Settings.changed:Connect(applyVolumes)
applyVolumes()

-- An AudioFader that follows the effects slider and Mute, for screens that use the newer
-- Audio API (AudioPlayer + Wire) instead of Sound objects, such as the summon screens.
-- Wire their players into it and it into their AudioDeviceOutput.
function Sound.effectsFader(parent: Instance): AudioFader
	local fader = Instance.new("AudioFader")
	fader.Name = "Effects volume"
	local function apply()
		fader.Volume = if Settings.get("muted") then 0 else curve(Settings.get("effects")) * EFFECTS_LEVEL
	end
	apply()
	local connection = Settings.changed:Connect(apply)
	fader.Destroying:Connect(function()
		connection:Disconnect()
	end)
	fader.Parent = parent
	return fader
end

-- One Sound per effect, cloned when it plays so quick repeats can overlap.
local templates: { [string]: Sound } = {}
for name, info in EFFECTS do
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = "rbxassetid://" .. info.id
	s.Volume = info.volume
	s.SoundGroup = effectsGroup
	s.Parent = effectsGroup
	templates[name] = s
end

local lastPlayed: { [string]: number } = {}
local rng = Random.new()

-- Plays one effect. Repeats of the same effect within 50 ms are dropped, so ten hits
-- landing at once don't stack into one loud burst.
function Sound.play(name: string, volumeScale: number?)
	local template = templates[name]
	if not template then
		return
	end
	local now = os.clock()
	if lastPlayed[name] and now - lastPlayed[name] < 0.05 then
		return
	end
	lastPlayed[name] = now
	local s = template:Clone()
	local wander = EFFECTS[name].wander
	s.PlaybackSpeed = 1 + rng:NextNumber(-wander, wander)
	s.Volume = template.Volume * (volumeScale or 1)
	s.Parent = effectsGroup
	s.Ended:Once(function()
		s:Destroy()
	end)
	s:Play()
	task.delay(10, function()
		if s.Parent then
			s:Destroy()
		end
	end)
end

-- Music --------------------------------------------------------------------------------

local currentList: string? = nil
local currentSound: Sound? = nil
local listToken = 0
local ducked = false

local function targetVolume(): number
	return if ducked then MUSIC_LEVEL * 0.15 else MUSIC_LEVEL
end

local function fadeOut(s: Sound)
	local t = TweenService:Create(s, TweenInfo.new(FADE), { Volume = 0 })
	t.Completed:Once(function()
		s:Destroy()
	end)
	t:Play()
end

local function shuffled(list: { number }): { number }
	local copy = table.clone(list)
	for i = #copy, 2, -1 do
		local j = rng:NextInteger(1, i)
		copy[i], copy[j] = copy[j], copy[i]
	end
	return copy
end

-- Switches to a music list ("hub", "campaign", "bold", "boss"), fading across.
-- Asking for the list that is already playing does nothing.
function Sound.music(list: string)
	if list == currentList or not MUSIC[list] then
		return
	end
	currentList = list
	listToken += 1
	local token = listToken
	if currentSound then
		fadeOut(currentSound)
		currentSound = nil
	end
	task.spawn(function()
		while token == listToken do
			for _, id in shuffled(MUSIC[list]) do
				if token ~= listToken then
					return
				end
				local s = Instance.new("Sound")
				s.Name = "Music"
				s.SoundId = "rbxassetid://" .. id
				s.SoundGroup = musicGroup
				s.Volume = 0
				s.Parent = musicGroup
				currentSound = s
				s:Play()
				TweenService:Create(s, TweenInfo.new(FADE), { Volume = targetVolume() }):Play()
				-- Wait for the track to finish, or for another list to take over.
				local done = false
				s.Ended:Once(function()
					done = true
				end)
				local waited = 0
				while not done and token == listToken and s.Parent do
					waited += task.wait(0.25)
					if s.TimeLength > 0 and waited > s.TimeLength + 2 then
						break -- Ended can be missed if the track failed to load
					end
					if s.TimeLength == 0 and waited > 15 then
						break -- the track never loaded: try the next one
					end
				end
				if token ~= listToken then
					return
				end
				if s.Parent then
					s:Destroy()
				end
			end
		end
	end)
end

-- Plays a sting over the music, which dips while it plays.
function Sound.sting(name: string)
	local id = STINGS[name]
	if not id then
		return
	end
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = "rbxassetid://" .. id
	s.SoundGroup = musicGroup
	s.Volume = 0.35
	s.Parent = musicGroup
	Sound.duck(true)
	s.Ended:Once(function()
		s:Destroy()
		Sound.duck(false)
	end)
	s:Play()
	task.delay(20, function()
		if s.Parent then
			s:Destroy()
			Sound.duck(false)
		end
	end)
end

-- Lowers the music for a moment (a sting, a summon), or brings it back.
function Sound.duck(on: boolean)
	if ducked == on then
		return
	end
	ducked = on
	if currentSound then
		TweenService:Create(currentSound, TweenInfo.new(0.6), { Volume = targetVolume() }):Play()
	end
end

return Sound

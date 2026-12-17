-- Local 2D mix. Free Roblox Creator Store effects from Pro Sound Effects.
-- Cues share the flight clock. The output is scoped to this summon only.
local notes={
	air=9114374049, flame=9114463219, crossing=9114428740,
	deep=9114344217, distant=9114344079, boom=9125402735, thunder=9125403433,
	embers=9116395085, falling=9116418035, bell=9120288444,
}
local rng=Random.new()
local previous={}
local function choose(slot,choices)
	local index=rng:NextInteger(1,#choices)
	if choices[index]==previous[slot] then index=index%#choices+1 end
	previous[slot]=choices[index]
	return choices[index]
end
local function connect(parent,source,target)
	local wire=Instance.new("Wire")
	wire.SourceInstance=source
	wire.TargetInstance=target
	wire.Parent=parent
end
return function(folder,impact,turn,rare,solo,reduced)
	local output=Instance.new("AudioDeviceOutput",folder)
	output.Player=game.Players.LocalPlayer
	local bus=Instance.new("AudioFader",folder)
	bus.Name="Summon mix"
	-- The mix goes through the player's effects volume and Mute (Settings window).
	local volume=require(script.Parent.Parent.Sound).effectsFader(folder)
	connect(bus,bus,volume)
	connect(volume,volume,output)
	local cues={}
	local function cue(id,start,gain,rate,duration,offset)
		local a=Instance.new("AudioPlayer")
		a.Name=id
		a.Asset="rbxassetid://"..notes[id]
		a.Volume=0
		a.PlaybackSpeed=rate
		a.Parent=folder
		connect(a,a,bus)
		table.insert(cues,{a=a,start=start,volume=gain,rate=rate,duration=duration,offset=offset or 0})
	end
	local land=if reduced then .53 else turn
	local pitch=rng:NextNumber(.91,1.08)
	if not reduced then
		local wind=choose("wind",{"distant","deep"})
		cue(wind,.02,.36,pitch*.88,impact-.22,if wind=="deep" then .93 else .29)
		local flyby=choose("flight",{"crossing","air"})
		cue(flyby,.63,if flyby=="air" then .52 else .43,pitch,impact-.83,if flyby=="air" then .36 else 0)
		if solo or rng:NextNumber()<.58 then cue("flame",rng:NextNumber(1.47,1.84),.26,1.22/pitch,1.14) end
		if rare then
			cue(choose("impact",{"thunder","boom"}),impact-.015,.87,.84*pitch,land-impact+.14)
		end
	end
	-- One musical gesture per pull. Keep the burn and the reveal distinct.
	local tone=choose("landing",{"falling","bell","embers"})
	local start=if reduced then .28 elseif rare then impact+.11 else land-.79
	local gain=if tone=="bell" then .16 elseif tone=="falling" then .64 else 1.23
	cue(tone,start,gain,(if solo then 1.23 else 1.08)*pitch,math.min(2.1,land+.92-start),if tone=="bell" then 0 else .25)
	local function sync(t)
		for _,q in cues do
			local dt=t-q.start
			if dt<0 or q.done then continue end
			local a=q.a
			if dt>=q.duration then
				q.done=true
				a:Stop()
			elseif a.IsReady then
				a.Volume=q.volume*math.clamp((q.duration-dt)/.19,0,1)
				if not q.started then
					q.started=true
					local start=q.offset+dt*q.rate
					if start<a.TimeLength then a.TimePosition=start a:Play() end
				end
			end
		end
	end
	return sync
end
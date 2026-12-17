-- Local 2D mix. Free Roblox Creator Store effects from Pro Sound Effects.
-- Cues share the flight clock. The output is scoped to this summon only.
local notes={
	shimmer=9116395089, glint=9116394545, wind=9125647212,
	pass=9125648149, rush=9125647922, boom=9125404320,
	drone=9114344079, cascade=9116418035, bell=9120288444,
}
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
	connect(bus,bus,output)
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
	local land=turn+1.17
	if not reduced then
		cue("drone",0,.48,.88,impact-.2,.58)
		cue("shimmer",.06,1.3,.81,1.65)
		cue("wind",.22,.69,1.11,1.8,.67)
		cue("pass",.61,.36,.89,.8)
		cue("rush",1.25,.34,1.04,1.17)
		cue("cascade",1.46,.94,1.23,impact-1.63,.39)
		cue("wind",impact-.91,.88,1.42,.76,1.03)
		-- Leave a breath before the hit. One bass transient covers every Mythic.
		cue("boom",impact-.025,if rare then .88 else .44,if rare then .84 else 1.17,turn-impact+.59)
		cue("shimmer",impact+.06,1.5,if rare then .84 else 1.19,1.32)
		if rare then
			cue("drone",impact,.48,1.07,1.33,1.07)
			cue("pass",impact-.1,.43,.67,1.03)
		end
		cue("rush",turn-.19,.31,.87,1.21)
		cue("cascade",turn+.21,.86,1.36,1.12,.42)
	else
		land=.55
	end
	-- Open fifth on the way into the card fan.
	cue("bell",land-.34,.17,1,1.26)
	cue("bell",land-.16,.13,1.498,1.13)
	cue("glint",land-.09,1.8,if solo then 1 else 1.26,1.12)
	cue("shimmer",land,.98,1.49,1.28)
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
local service=game:GetService("SoundService")
local ids={deep=9114344217,bell=9120288444,boom=9125402735,crack=9125403433,
	wind=9114374049,shimmer=9116418035,fire=9114463219}
return function(container,plan)
	local device=Instance.new("AudioDeviceOutput",container)
	device.Player=game.Players.LocalPlayer
	-- Everything goes through the player's effects volume and Mute (Settings window).
	local output=require(script.Parent.Parent.Sound).effectsFader(container)
	local link=Instance.new("Wire",output)
	link.SourceInstance=output
	link.TargetInstance=device
	local cues={}
	local pulse
	if not plan.reduced then
		pcall(function()
			pulse=Instance.new("HapticEffect",container)
			pulse.Type=Enum.HapticEffectType.GameplayExplosion
		end)
	end
	-- Players are shared between the cues of one sound, because a ten pull has about a hundred cues.
	local free={}
	local function create(key)
		local p=Instance.new("AudioPlayer")
		p.Name=key
		p.Asset="rbxassetid://"..ids[key]
		p.Parent=container
		local w=Instance.new("Wire",p)
		w.SourceInstance=p
		w.TargetInstance=output
		return p
	end
	for key in ids do free[key]={create(key)} end
	local function release(v)
		v.p:Stop()
		table.insert(free[v.key],v.p)
		v.p,v.active=nil,false
	end
	local function cue(key,t,gain,speed,len,hit,offset)
		table.insert(cues,{key=key,t=t,gain=gain,speed=speed,len=len,hit=hit,offset=offset or 0})
	end
	local function impact(t,gain)
		cue("boom",t,gain,.83,1.1,true)
		cue("crack",t,.57*gain,1.36,.45)
		cue("shimmer",t,.53*gain,1.15,1.05,false,.25)
	end
	if plan.reduced then
		for _,v in plan.shots do cue("bell",v.at+v.hit,.09,1+.1*v.rank,1) end
	else
		cue("deep",0,.22,.81,3.72)
		for i=1,3 do cue("crack",.8+(i-1)*.44,.19+i*.035,1.12+i*.22,.23) end
		for i=1,plan.lead.rank do cue("bell",2.2+(i-1)*.16,.105,.71*2^((i-1)/5),.43) end
		cue("wind",3.22,.41,1.58,.53,false,.35)
		impact(4,.6)
		for _,v in plan.shots do
			local a=v.at
			cue("deep",a,.18,.76,v.hit,false,.7)
			impact(a+v.hit,.39+.1*v.rank)
			if v.spec and v.rank>=3 then cue(if v.id=="Pyre" then "fire" else "wind",a+v.hit,.26,1.3,.76) end
			for j=1,v.rank do cue("bell",a+v.title+.09*j,.1,1.12*2^((j-1)/6),.54) end
		end
	end
	local last=-1
	return function(t,muted,seek)
		local now=service:GetMixerTime()
		for _,v in cues do
			local dt=t-v.t
			if v.p and (muted or seek or dt>=v.len or dt<0) then release(v) end
			if muted or dt<0 or dt>=v.len then continue end
			if v.hit and pulse and last<v.t and not seek then pcall(function() pulse:Play() end) end
			local p=v.p
			if not p then
				p=table.remove(free[v.key]) or create(v.key)
				p.PlaybackSpeed=v.speed
				v.p=p
			end
			p.Volume=v.gain*math.clamp((v.len-dt)/.11,0,1)
			if not v.active and p.IsReady then
				p.TimePosition=math.min(v.offset+dt*p.PlaybackSpeed,p.TimeLength)
				p:Play(now)
				v.active=true
			end
		end
		last=t
	end
end

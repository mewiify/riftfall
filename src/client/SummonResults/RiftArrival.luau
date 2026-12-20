local run=game:GetService("RunService")
local P=require(script.Parent.ArrivalPlan)
return function(gui,results,present,options)
	local opts=if run:IsStudio() then options or {} else {}
	local reduced=opts.reduced
	if reduced==nil then
		-- The short arrival: for Reduce motion, and for Reduce effects on slower phones.
		local Settings=require(script.Parent.Parent.Settings)
		reduced=Settings.reducedMotion() or Settings.get("reducedEffects")
	end
	local plan=P.make(results,reduced)
	local stack={}
	local closed=false
	local function own(f)
		if closed then pcall(f) else table.insert(stack,f) end
	end
	local function finish(cancel)
		if closed then return end
		closed=true
		for i=#stack,1,-1 do
			local ok,err=pcall(stack[i])
			if not ok then warn(err) end
		end
		table.clear(stack)
		if not cancel and gui.Parent then present(not reduced) end
	end
	local function connect(signal,f)
		local c=signal:Connect(f)
		own(function() c:Disconnect() end)
	end
	connect(gui.Destroying,function() finish(true) end)
	local ctl={plan=plan,paused=opts.time~=nil,time=opts.time or 0,frames=0,seconds=0}
	local ready=false
	local function build()
		local root=Instance.new("TextButton")
		root.Name="RiftArrival"
		root.AutoButtonColor=false
		root.Text=""
		root.Size=UDim2.fromScale(1,1)
		root.BackgroundColor3=Color3.fromRGB(4,5,20)
		root.BorderSizePixel=0
		root.Selectable=false
		root.Parent=gui
		own(function() root:Destroy() end)
		-- Unpack one sheet per frame behind the dark cover, so the screen never freezes for long.
		local art=require(script.Parent.GateArt)
		for _,name in art.all do
			own(art.retain(name))
			task.wait()
			if closed then return end
		end
		local skip=Instance.new("TextButton",root)
		skip.Name="Skip"
		skip.Text=if #plan.shots>1 then "Skip all  ››" else "Skip  ››" -- tapping anywhere else goes to the next hero
		skip.Font=Enum.Font.BuilderSansMedium
		skip.TextSize=16
		skip.Size=UDim2.fromOffset(if #plan.shots>1 then 124 else 102,42)
		skip.AnchorPoint=Vector2.new(1,0)
		skip.Position=UDim2.new(1,-12,0,12)
		skip.BackgroundColor3=Color3.fromRGB(13,17,38)
		skip.BackgroundTransparency=.19
		skip.TextColor3=Color3.fromRGB(255,241,209)
		skip.ZIndex=100000
		Instance.new("UICorner",skip).CornerRadius=UDim.new(0,10)
		local stroke=Instance.new("UIStroke",skip)
		stroke.ApplyStrokeMode=Enum.ApplyStrokeMode.Border
		stroke.Color=Color3.fromRGB(209,172,101)
		stroke.Transparency=.25
		function ctl.skip() finish(false) end
		connect(skip.Activated,ctl.skip)
		local layers=require(script.Parent.ArrivalLayers)(root)
		local stage=require(script.Parent.ArrivalStage)(root,plan,layers)
		if closed then return end
		local sound=require(script.Parent.ArrivalAudio)(root,plan)
		local gate=require(script.Parent.ArrivalGate)(gui,plan,own,layers)
		local function draw(t,seek)
			if closed then return end
			if t>=plan.length then finish(false) return end
			if opts.forceError and t>=opts.forceError then error("Forced preview failure") end
			local shot
			for _,v in plan.shots do if t>=v.at then shot=v end end
			local u=if shot then t-shot.at else 0
			layers.begin()
			if shot then stage(t,shot,u) else gate(t) end
			layers.finish()
			sound(t,ctl.paused,seek)
			ctl.time=t
		end
		local function safe(t,seek)
			local ok,err=xpcall(draw,debug.traceback,t,seek)
			if not ok then warn("Arrival interrupted",err) finish(false) end
		end
		function ctl.seek(t,play)
			ctl.paused=not play
			safe(math.max(0,t),true)
		end
		function ctl.resume() ctl.paused=false end
		function ctl.next()
			if ctl.time<.3 then return end
			for _,v in plan.shots do
				if v.at>ctl.time then ctl.seek(v.at,true) return end
			end
			finish(false)
		end
		connect(root.Activated,ctl.next)
		ready=true
		safe(ctl.time,false)
		connect(run.PreRender,function(dt)
			if closed then return end
			if not gui.Parent then finish(true) return end
			if ctl.paused then return end
			ctl.frames+=1
			ctl.seconds+=dt
			-- A suspended Studio window or a slow decode must not consume whole shots.
			safe(ctl.time+math.min(dt,1/15),false)
		end)
		connect(root:GetPropertyChangedSignal("AbsoluteSize"),function()
			if ctl.paused then safe(ctl.time,true) end
		end)
	end
	local ok,err=xpcall(build,debug.traceback)
	if not ok then
		finish(not ready)
		if not ready then error(err) end
		warn(err)
	end
	return ctl
end

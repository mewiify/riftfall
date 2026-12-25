-- Jade Valley. Artwork loads on first reveal only. The server decides every pull.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Encoding = game:GetService("EncodingService")
local CaptureService = game:GetService("CaptureService")
local Duelist = require(script.Parent:WaitForChild("DuelistArt"))
local Riftwalker = require(script.Parent:WaitForChild("RiftwalkerArt"))
local Shortlist = require(script.Parent:WaitForChild("ShortlistArt"))
local StormCaller = Shortlist.heroes.StormCaller
local Drummer = require(script.Parent:WaitForChild("DrummerArt"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local SketchCard = require(script.Parent:WaitForChild("SketchCard"))
local Config = require(Shared.Progression.Config)
local Featured = require(Shared.Progression.Featured)
local Heroes = require(Shared.Combat.HeroData)
local index = require(script:WaitForChild("SheetIndex"))
local Rewards = {}
local active

local function pixels(name)
	local spec = index.Sheets[name]
	local segments = {}
	for i = 1, spec[3] do
		segments[i] = require(script:WaitForChild(name .. i, 8))
	end
	local compressed = Encoding:Base64Decode(buffer.fromstring(table.concat(segments)))
	local data = Encoding:DecompressBuffer(compressed, Enum.CompressionAlgorithm.Zstd)
	local size = Vector2.new(spec[1], spec[2])
	assert(buffer.len(data) == size.X * size.Y * 4, "Invalid reward image size")
	return data, spec[1], size
end

local region = require(script.Parent:WaitForChild("CardRegions"))(pixels,"Summon card")

local function make(class, parent, name, z, props)
	local o = Instance.new(class)
	o.Name, o.ZIndex, o.BackgroundTransparency, o.BorderSizePixel = name, z, 1, 0
	for k,v in props do o[k] = v end
	o.Parent = parent
	return o
end

local function picture(p,id,x,y,w,h,z)
	local r = assert(index.Rects[id], id)
	-- Cache just the visible artwork. The valley, seals and buttons share one source page.
	local content, release = region(r[1], id, r)
	local label = make("ImageLabel",p,id,z,{
		Position=UDim2.fromOffset(x,y), Size=UDim2.fromOffset(w,h),
		ImageContent=content, ScaleType=Enum.ScaleType.Stretch
	})
	label.Destroying:Once(release)
	return label
end
local function label(p,text,x,y,w,h,z)
	return make("TextLabel",p,"Label",z,{
		Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),
		Font=Enum.Font.BuilderSansBold,TextScaled=true,TextColor3=Color3.fromRGB(255,249,236),Text=text
	})
end
local function button(p,name,x,y,w,h,z)
	return make("TextButton",p,name,z,{
		Text="",Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),
		Selectable=true,AutoButtonColor=false
	})
end
local function amount(n)
	local s = tostring(n)
	while true do
		local grouped, count = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
		if count == 0 then return s end
		s = grouped
	end
end

local function card(root, result, position)
	local id = result.id
	local def = Heroes[id]
	local tier = result.rarity or def.rarity
	local holder = make("Frame",root,"Card"..position,3,{Size=UDim2.fromOffset(134,456)})
	holder:SetAttribute("HeroId",id)
	holder:SetAttribute("Rarity",tier)
	holder:SetAttribute("IsNew",result.new == true)
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	local ray = picture(holder,"Ray"..tier,-18,-107,170,666,1)
	ray.ImageTransparency = if tier == "Common" then 0.79 else 0.36
	local reveal = "Reveal"..id
	local hasPortrait = index.Rects[reveal] ~= nil
	picture(holder,if hasPortrait then reveal else "Base"..tier,0,0,134,426,2)
	if UIKit.isPhone() then
		label(holder,string.upper(tier),6,17,122,30,3) -- the page is drawn at under half its size there
	else
		label(holder,string.upper(tier),9,23,116,16,3)
	end
	local passive = def.passive.id
	local skill = def.abilities[1] and UIKit.abilityKey(def.abilities[1].id)
	if not hasPortrait then -- no art yet: a pencil sketch with an "Art coming" tag
		SketchCard.draw(holder,tier,{x=9,y=50,w=116,h=268,z=3})
	end
	local title = label(holder,def.name,5,347,124,25,4)
	if #def.name>10 and def.name:find(" ") then
		title.Text=def.name:gsub(" ","\n")
		title.Position=UDim2.fromOffset(5,322)
		title.Size=UDim2.fromOffset(124,52)
	end
	picture(holder,"Seal"..tier,37,389,60,60,4)
	local slot=Shortlist.skills[passive]
	if slot then
		local mark=slot[1].icon(holder,slot[2])
		mark.Position=UDim2.fromOffset(67,419)
		mark.Size=UDim2.fromOffset(42,42)
		mark.ZIndex=5
	elseif (passive=="StrikeBack" and Duelist.ready) or (passive=="ChainLightning" and StormCaller.ready) or (passive=="RiftPower" and Riftwalker.ready) then
		local mark=if passive=="StrikeBack" then Duelist.icon(holder,3) elseif passive=="RiftPower" then Riftwalker.icon(holder,4) else StormCaller.icon(holder,3)
		mark.Position=UDim2.fromOffset(67,419)
		mark.Size=UDim2.fromOffset(42,42)
		mark.ZIndex=5
	elseif passive=="RallyFrontAtStart" and Drummer.ready then
		local mark=Drummer.icon(holder,3)
		mark.Position=UDim2.fromOffset(67,419)
		mark.Size=UDim2.fromOffset(42,42)
		mark.ZIndex=5
	else
		UIKit.icon(if skill and UIKit.hasIcon(skill) then skill else def.row.."Row",{
			Position=UDim2.fromOffset(46,398),Size=UDim2.fromOffset(42,42),ZIndex=5
		}).Parent=holder
	end
	if result.new then picture(holder,"New",30,-15,74,28,6) end
	if result.spare then -- a spare copy of a max-star hero turned into Rift Cores
		local note=label(holder,"+"..result.spare.." Rift Cores",-6,-17,146,30,6)
		note.BackgroundTransparency=0
		note.BackgroundColor3=Color3.fromRGB(64,40,120)
		note.TextColor3=Color3.fromRGB(214,190,255)
		Instance.new("UICorner",note).CornerRadius=UDim.new(0,8)
		local pad=Instance.new("UIPadding",note)
		pad.PaddingLeft,pad.PaddingRight,pad.PaddingTop,pad.PaddingBottom=UDim.new(0,6),UDim.new(0,6),UDim.new(0,4),UDim.new(0,4)
	end
	return {box=holder,scale=scale}
end

local function mount(gui,results,onRepeat,animate)
	local count=#results
	local price=if count==10 then Config.SummonTenCost else Config.SummonCost
	local cover=button(gui,"Dismiss",0,0,0,0,1)
	cover.Size=UDim2.fromScale(1,1)
	cover.Selectable=false
	cover.BackgroundColor3=Color3.fromRGB(11,29,44)
	cover.BackgroundTransparency=0
	local landscape=picture(cover,"Landscape",0,0,0,0,1)
	landscape.Size=UDim2.fromScale(1,1)
	landscape.ScaleType=Enum.ScaleType.Crop
	local board=make("Frame",gui,"Results",2,{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5)})
	local fit=Instance.new("UIScale")
	fit.Parent=board
	local heading=picture(board,"Heading",0,0,570,160,2)
	local cards={}
	for i,r in results do cards[i]=card(board,r,i) end
	local again=button(board,"Repeat",0,0,320,128,6)
	picture(again,"Repeat"..count,10,0,300,78,1)
	UIKit.icon("Gems",{Position=UDim2.fromOffset(97,86),Size=UDim2.fromOffset(31,31),ZIndex=2}).Parent=again
	local cost=label(again,amount(price),138,90,114,24,2)
	cost.TextXAlignment=Enum.TextXAlignment.Left
	again.Visible=onRepeat~=nil -- the event banner's pulls have no Repeat here (it is priced in gems)
	local share=button(board,"Share",0,0,192,108,6)
	picture(share,"Share",22,27,128,54,2)
	local done=button(board,"Continue",0,0,290,108,6)
	picture(done,"Continue",14,30,266,48,2)
	local continueSize=Instance.new("UIScale")
	continueSize.Parent=done
	local notice=label(board,"",0,0,680,44,12)
	notice.Visible=false
	notice.BackgroundColor3=Color3.fromRGB(17,27,52)
	notice.BackgroundTransparency=.04
	Instance.new("UICorner",notice)
	local function layout()
		local size=cover.AbsoluteSize
		if size.X<1 or size.Y<1 then return end
		local narrow=size.X/size.Y<1.1
		local W,H=if narrow then 830 else 1600,if narrow then 1490 else 900
		board.Size=UDim2.fromOffset(W,H)
		fit.Scale=math.min(size.X/W,size.Y/H)
		heading.Position=UDim2.fromOffset(W/2-285,if narrow then 68 else 37)
		for i,v in cards do
			local cols=if count==1 then 1 elseif narrow then 5 else 10
			local s=if count==1 then (if narrow then 1.92 else 1.14) else 1
			if v.landing then v.landing:Cancel() v.landing=nil end
			v.scale.Scale=s
			local x=W/2 + ((i-1)%cols-(cols-1)/2)*148-67*s
			local y=if count==1 then (if narrow then 305 else 218) elseif narrow then 289+math.floor((i-1)/cols)*495 else 254
			v.box.AnchorPoint=Vector2.new(.5,.5)
			v.box.Position=UDim2.fromOffset(x+67*s,y+228*s)
		end
		again.Position=UDim2.fromOffset(W/2-160,H-140)
		share.Position=UDim2.fromOffset(if narrow then 5 else 43,H-142)
		continueSize.Scale=if narrow then .80 else 1
		done.Position=UDim2.fromOffset(W-(if narrow then 242 else 326),if narrow then H-148 else H-142)
		notice.Position=UDim2.fromOffset(W/2-340,H-195)
	end
	cover:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	layout()
	-- The centers match the closing columns of light. Reveal outward from
	-- the middle without delaying the buttons or changing reward order.
	if animate then
		local tweenService=game:GetService("TweenService")
		for i,v in cards do
			local target=v.scale.Scale
			local delayTime=math.abs(i-(count+1)*.5)*.027
			local info=TweenInfo.new(.43,Enum.EasingStyle.Back,Enum.EasingDirection.Out,0,false,delayTime)
			v.scale.Scale=target*.54
			v.landing=tweenService:Create(v.scale,info,{Scale=target})
			v.landing:Play()
		end
		-- The last card of light opens onto the valley, and the best pulls keep a small glint.
		local gateArt=require(script.GateArt)
		local ok,release=pcall(gateArt.retain,"GateGlow")
		if ok then
			gui.Destroying:Once(release)
			local flash=make("Frame",gui,"Exposure",20,{Size=UDim2.fromScale(1,1),BackgroundColor3=Color3.fromRGB(255,250,239),BackgroundTransparency=0})
			local clear=tweenService:Create(flash,TweenInfo.new(.42,Enum.EasingStyle.Sine,Enum.EasingDirection.Out),{BackgroundTransparency=1})
			clear.Completed:Once(function() flash:Destroy() end)
			clear:Play()
			for i,v in cards do
				local r=results[i]
				local tier=r.rarity or Heroes[r.id].rarity
				local color=UIKit.RARITY_COLORS[tier]:Lerp(Color3.new(1,1,1),.7)
				local light=gateArt.image("Column")
				light.ImageColor3=color
				light.ImageTransparency=.15
				light.Position=UDim2.fromOffset(67,213)
				light.Size=UDim2.fromOffset(150,470)
				light.ZIndex=8
				light.Parent=v.box
				local delayTime=.06+math.abs(i-(count+1)*.5)*.04
				local out=tweenService:Create(light,TweenInfo.new(.5,Enum.EasingStyle.Sine,Enum.EasingDirection.Out,0,false,delayTime),{ImageTransparency=1})
				out.Completed:Once(function() light:Destroy() end)
				out:Play()
				if tier=="Epic" or tier=="Rare" or tier=="Common" then continue end
				local glint=gateArt.image("Star")
				glint.ImageColor3=color
				glint.ImageTransparency=.1
				glint.Position=UDim2.fromOffset(113,58)
				glint.Size=UDim2.fromOffset(0,0)
				glint.ZIndex=9
				glint.Parent=v.box
				tweenService:Create(glint,TweenInfo.new(.35,Enum.EasingStyle.Sine,Enum.EasingDirection.Out,-1,true,2.6+i%4*.3),{Size=UDim2.fromOffset(92,92)}):Play()
			end
		end
	end
	local busy=false
	local shown=os.clock()
	local function close()
		if active==gui then active=nil end
		gui:Destroy()
	end
	local function dismiss()
		if not busy and os.clock()-shown>.8 then close() end -- quick taps through the reveals must not skip the results
	end
	cover.Activated:Connect(dismiss)
	done.Activated:Connect(dismiss)
	-- Repeating always presents the same odds and exact cost before any request.
	local prompt=button(board,"ConfirmRepeat",0,0,760,428,10)
	prompt.AnchorPoint=Vector2.new(.5,.5)
	prompt.Position=UDim2.fromScale(.5,.5)
	prompt.BackgroundColor3=Color3.fromRGB(14,25,48)
	prompt.BackgroundTransparency=.02
	prompt.Visible=false
	prompt.Selectable=false
	Instance.new("UICorner",prompt).CornerRadius=UDim.new(0,24)
	UIKit.outline(2,Color3.fromRGB(236,203,129)).Parent=prompt
	label(prompt,"Summon "..count.." for "..amount(price).." Gems?",30,30,700,39,3)
	local stars -- the featured heroes this window shows, which the next summon asks for
	local oddsTitle=label(prompt,"Odds per summon",50,93,660,25,3)
	oddsTitle.TextColor3=Color3.fromRGB(255,224,157)
	for i,odds in Config.RarityOdds do
		local x=37+(i-1)*138
		UIKit.icon(odds.rarity,{Position=UDim2.fromOffset(x+39,138),Size=UDim2.fromOffset(56,56),ZIndex=3}).Parent=prompt
		label(prompt,odds.rarity,x,203,134,23,3)
		label(prompt,tostring(odds.chance).."%",x,241,134,26,3)
	end
	local function choice(name,x,color)
		local b=button(prompt,name,x,307,305,84,4)
		b.BackgroundColor3=color
		b.BackgroundTransparency=0
		Instance.new("UICorner",b).CornerRadius=UDim.new(0,14)
		label(b,name,12,23,281,37,2)
		return b
	end
	local cancel=choice("Cancel",58,Color3.fromRGB(47,66,99))
	local confirm=choice("Summon",399,Color3.fromRGB(243,192,106))
	confirm.Label.TextColor3=Color3.fromRGB(22,25,49)
	again.Activated:Connect(function()
		if busy or prompt.Visible or not onRepeat then return end
		notice.Visible=false
		stars=Featured.current(workspace:GetServerTimeNow())
		oddsTitle.Text="Odds per summon. Featured: "..Featured.names(stars)
		prompt.Visible=true
	end)
	cancel.Activated:Connect(function() if not busy then prompt.Visible=false end end)
	local function message(t)
		notice.Text=t
		notice.Visible=true
		task.delay(3,function() if gui.Parent and notice.Text==t then notice.Visible=false end end)
	end
	confirm.Activated:Connect(function()
		if busy or not prompt.Visible or active~=gui then return end
		busy=true
		local ok,response=pcall(onRepeat,count,stars)
		if active~=gui then return end
		prompt.Visible=false
		busy=false
		if ok and response and response.ok then
			close()
			Rewards.show(response.result,onRepeat)
		else
			message(if ok and response and response.message then response.message else "Summon unavailable. Try again.")
		end
	end)
	share.Activated:Connect(function()
		if busy or prompt.Visible then return end
		busy=true
		local function unavailable()
			busy=false
			if active==gui then message("Sharing is unavailable on this device.") end
		end
		local ok=pcall(function()
			CaptureService:TakeScreenshotCaptureAsync(function(result,capture)
				if active~=gui or not busy then return end
				busy=false
				if result~=Enum.ScreenshotCaptureResult.Success or not capture then unavailable() return end
				local offered=pcall(function()
					CaptureService:PromptShareCapture(Content.fromObject(capture),"",function() end,function() end)
				end)
				if not offered then unavailable() end
			end,{UICaptureMode=Enum.UICaptureMode.All})
		end)
		if not ok then unavailable() end
		task.delay(6,function() if active==gui and busy and not prompt.Visible then unavailable() end end)
	end)
end

local function show(results,onRepeat,options)
	if type(results)~="table" or (#results~=1 and #results~=10) then return false end
	local gui=Instance.new("ScreenGui")
	gui.Name="SummonRewards"
	gui.DisplayOrder=100
	gui.ResetOnSpawn=false
	gui.ScreenInsets=Enum.ScreenInsets.DeviceSafeInsets
	gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
	if active then active:Destroy() end
	active=gui
	gui.Parent=Players.LocalPlayer.PlayerGui
	-- CardRegions retires the last result textures on a deferred callback.
	-- Allow any previous flight to release its camera before the next draw.
	task.wait()
	if active~=gui or not gui.Parent then return true end
	local presented=false
	local function present(animate)
		if presented then return end
		presented=true
		if active~=gui or not gui.Parent then return end
		local ok,err=pcall(mount,gui,results,onRepeat,animate)
		if not ok then
			warn("Falling back to text results",err)
			gui:ClearAllChildren()
			local close=button(gui,"Continue",0,0,0,0,1)
			close.Size=UDim2.fromScale(1,1)
			close.BackgroundColor3=Color3.fromRGB(16,19,43)
			close.BackgroundTransparency=0
			for i,v in results do
				local hero=Heroes[v.id]
				local tier=v.rarity or (hero and hero.rarity) or "Common"
				local name=if hero then hero.name else tostring(v.id)
				local row=label(close,name.."  ·  "..tier..(if v.new then "  NEW" elseif v.spare then "  +"..v.spare.." Rift Cores" else ""),0,0,1,1,2)
				row.TextColor3=UIKit.RARITY_COLORS[tier] or Color3.new(1,1,1)
				row.Size=UDim2.fromScale(.9,.057)
				row.Position=UDim2.fromScale(.05,.435+(i-(#results+1)/2)*.073)
			end
			local nextLabel=label(close,"Tap to continue",0,0,1,1,2)
			nextLabel.Size=UDim2.fromScale(.8,.041)
			nextLabel.Position=UDim2.fromScale(.1,.9)
			close.Activated:Connect(function()
				if active==gui then active=nil end
				gui:Destroy()
			end)
		end
	end
	local ok,control=pcall(function() return require(script.RiftArrival)(gui,results,present,options) end)
	if not ok then
		warn("Rift Arrival unavailable, using Starfall",control)
		local fallback,err=pcall(function()
			local rarities={}
			for i,r in results do rarities[i]=r.rarity or Heroes[r.id].rarity end
			require(script.Starfall)(gui,rarities,present)
		end)
		if not fallback then warn(err) present() end
	end
	return true,control
end
function Rewards.show(results,onRepeat)
	return (show(results,onRepeat))
end
if game:GetService("RunService"):IsStudio() then
	function Rewards.preview(results,options)
		local _,control=show(results,function()
			-- The existing confirmation flow can also be exercised without a remote.
			return {ok=true,result=results}
		end,options or {})
		Rewards.control=control
		return control
	end
end
Rewards.picture = picture
return Rewards

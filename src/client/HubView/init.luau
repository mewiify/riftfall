-- Riftfall | approved campaign, party, hero and event compositions.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Encoding = game:GetService("EncodingService")

local Duelist = require(script.Parent:WaitForChild("DuelistArt"))
local Riftwalker = require(script.Parent:WaitForChild("RiftwalkerArt"))
local Shortlist = require(script.Parent:WaitForChild("ShortlistArt"))
local StormCaller = Shortlist.heroes.StormCaller
local Drummer = require(script.Parent:WaitForChild("DrummerArt"))
local Beekeeper = require(script.Parent:WaitForChild("BeekeeperArt"))
local Acrobat = require(script.Parent:WaitForChild("AcrobatArt"))
local FrostKnight = require(script.Parent:WaitForChild("FrostKnightArt"))
local UIKit = require(script.Parent:WaitForChild("UIKit"))
local SketchCard = require(script.Parent:WaitForChild("SketchCard"))
local HubScene = require(script.Parent:WaitForChild("HubScene"))
local Config = require(Shared.Progression.Config)
local Heroes = require(Shared.Combat.HeroData)
local index = require(script:WaitForChild("SheetIndex"))


local function pixels(name)
	local spec = index.Sheets[name]
	local segments = {}
	for i = 1, spec[3] do
		segments[i] = require(script:WaitForChild(name .. i, 8))
	end
	local compressed = Encoding:Base64Decode(buffer.fromstring(table.concat(segments)))
	local data = Encoding:DecompressBuffer(compressed, Enum.CompressionAlgorithm.Zstd)
	local size = Vector2.new(spec[1], spec[2])
	assert(buffer.len(data) == size.X * size.Y * 4, "Invalid hub image size")
	return data, spec[1], size
end

local region = require(script.Parent:WaitForChild("CardRegions"))(pixels,"Hub card")

local function make(class, parent, name, z, props)
	local o = Instance.new(class)
	o.Name, o.ZIndex, o.BackgroundTransparency, o.BorderSizePixel = name, z, 1, 0
	for k,v in props do o[k] = v end
	o.Parent = parent
	return o
end

local function picture(p,id,x,y,w,h,z)
	local r = assert(index.Rects[id], id)
	local content, release = region(r[1], id, r)
	local label = make("ImageLabel",p,id,z,{
		Position=UDim2.fromOffset(x,y), Size=UDim2.fromOffset(w,h),
		ImageContent=content, ScaleType=Enum.ScaleType.Stretch
	})
	label.Destroying:Once(release)
	return label
end

local Rules=require(Shared.Progression.Rules)
local UnitFilter=require(Shared.Progression.UnitFilter)
local Featured=require(Shared.Progression.Featured)
local Evolution=require(Shared.Progression.Evolution)
local Evolutions=require(Shared.Combat.Evolutions)
local NewHeroes=require(Shared.Progression.NewHeroes)
local Campaign=require(Shared.Progression.Campaign)
local BossChallenge=require(Shared.Progression.BossChallenge)
local Story=require(Shared.Progression.Story)
local StageStars=require(Shared.Progression.StageStars)
local NavAlerts=require(Shared.Progression.NavAlerts)
local Fields=require(script.Parent:WaitForChild("Battlefields"))
local Enemies=require(Shared.Combat.EnemyData)
local TeamBuilder=require(script.Parent:WaitForChild("TeamBuilder"))
local rewards=require(script.Parent.SummonResults)
local Observatory=require(script:WaitForChild("Observatory"))
local preview=require(script.Parent.PyreShowcase)
local PassiveStars=require(script.Parent.PassiveStars)
local Keywords=require(script.Parent.Keywords)
local Results=require(script.Parent.Results)
local Backstory=require(script.Parent:WaitForChild("Backstory"))
local pos=UDim2.fromOffset
local white,gold,mint,mist,ink=Color3.fromHex("FFF8E9"),Color3.fromHex("FFDE93"),Color3.fromHex("92FFF1"),Color3.fromHex("CEDDF4"),Color3.fromHex("101933")
local colors={Common=mist,Rare=mint,Epic=Color3.fromHex("E4B5FF"),Legendary=gold,Mythic=Color3.fromHex("FFB1C1")}
local function num(n)
 local s=tostring(n)
 return (s:reverse():gsub("(%d%d%d)","%1,"):reverse():gsub("^,",""))
end
-- Screen motion. Every number that shapes the feel lives in this table (seconds and hub units).
local RunService=game:GetService("RunService")
local TweenService=game:GetService("TweenService")
local UserInput=game:GetService("UserInputService")
local Settings=require(script.Parent:WaitForChild("Settings")) -- reducedMotion(): the player's choice, or the device's
local Motion={
 Exit=.10,      -- the old screen gets out of the way
 Delay=.045,    -- the new one starts before the old one has finished
 Enter=.28,     -- the new one arrives fast and settles
 Stagger=.035,  -- right panel follows the left
 Slide=44,      -- sideways travel between tabs
 Rise=28,       -- upward travel when going deeper
 Glide=.24,     -- gold tab marker
 Flight=.34,    -- hero card growing out of the tile you tapped
 Backdrop=.42,  -- sky to valley and back
 Veil=.22,      -- hub to battle and back
 Pop=.16,       -- popups
 pressed=nil,
}
-- Where tabs sit relative to each other, so the same trip always moves the same way.
local ORDER={modes=1,units=2,events=3,campaign=4,summon=5}
local PARENT={tower="modes",boss="modes",duo="modes",expeditions="modes",weekly="modes",winter="events",banner="events"}
function Motion.tab(mode) -- the menu button a page belongs to
 local key=PARENT[mode] or mode
 return "Go"..key:sub(1,1):upper()..key:sub(2)
end
function Motion.route(a,b,heading)
 if a.mode~=b.mode then
  if PARENT[b.mode]==a.mode then return "depth",1 end
  if PARENT[a.mode]==b.mode then return "depth",-1 end
  return "tab",if (ORDER[PARENT[b.mode] or b.mode] or 3)>=(ORDER[PARENT[a.mode] or a.mode] or 3) then 1 else -1
 end
 if a.folio~=b.folio then return "depth",if b.folio then 1 else -1 end
 if a.detail~=b.detail then
  if not a.detail then return "hero",1 end
  if not b.detail then return "depth",-1 end
  return "step",heading
 end
 if a.which~=b.which then return "step",heading end
 if a.stage~=b.stage then return "step",if (b.stage or 0)>(a.stage or 0) then 1 else -1 end
 return nil,0
end
local function ease(t,style)
 return TweenService:GetValue(math.clamp(t,0,1),style or Enum.EasingStyle.Quint,Enum.EasingDirection.Out)
end
-- A press that is still down must not lose its button, so clean-up waits for the finger to lift.
local held=false
local function isPress(input)
 return input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch
end
UserInput.InputBegan:Connect(function(input) if isPress(input) then held=true end end)
UserInput.InputEnded:Connect(function(input) if isPress(input) then held=false end end)
-- Hold one object in a group just big enough for it. Groups only exist while something is moving:
-- Roblox lowers their resolution on weak devices, so resting screens never sit inside one.
local PAD=48
local function wrap(parent,o,x,y,z)
 local w,h=o.Size.X.Offset,o.Size.Y.Offset
 local home,at=o.Parent,o.Position
 local g=make("CanvasGroup",parent,"Motion",z or o.ZIndex,{Position=pos(x-PAD,y-PAD),Size=pos(w+2*PAD,h+2*PAD)})
 o.Parent=g
 o.Position=pos(PAD+o.AnchorPoint.X*w,PAD+o.AnchorPoint.Y*h)
 return {group=g,x=x-PAD,y=y-PAD,release=function()
  if o.Parent==g then o.Parent=home o.Position=at end
  g:Destroy()
 end}
end

local function frame(p,name,x,y,w,h,z)
 return make("Frame",p,name,z or 2,{Position=pos(x,y),Size=pos(w,h)})
end
local function fill(f,c,t)
 f.BackgroundColor3=c
 f.BackgroundTransparency=t or 0
 return f
end
-- A phone held sideways draws the hub canvas at about a third of its size (set in View.new's layout). There, small
-- text gets a taller box around the same middle line, so it can grow into the room beside it.
local phone=false
local function readable(y,h)
 if not phone or h>=40 then return y,h end
 local tall=math.clamp(h*1.25,31,40)
 return y-(tall-h)/2,tall
end
local function label(p,s,x,y,w,h,c,left,title)
 y,h=readable(y,h)
 local l=make("TextLabel",p,"Caption",5,{Position=pos(x,y),Size=pos(w,h),Text=tostring(s),TextColor3=c or white,
 TextScaled=true,Font=Enum.Font.BuilderSansBold,TextXAlignment=if left then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center})
 if title then l.FontFace=UIKit.TITLE_FONT; l.TextStrokeTransparency=.6; l.TextStrokeColor3=Color3.fromHex("050C1D") end
 return l
end
local duelIcons={StrikeBack=3,EnGarde=1,Flurry=2}
local riftIcons={RiftPower=4,Unravel=1,RiftTear=2,VoidStep=3}
local function icon(p,key,x,y,s)
 local slot=Shortlist.skills[key]
 if slot then
  local o=slot[1].icon(p,slot[2])
  o.Position=pos(x+s/2,y+s/2)
  o.Size=pos(s,s)
  o.ZIndex=4
  return o
 end
 if duelIcons[key] and Duelist.ready then
  local o=Duelist.icon(p,duelIcons[key])
  o.Position=pos(x+s/2,y+s/2)
  o.Size=pos(s,s)
  o.ZIndex=4
  return o
 end
 if riftIcons[key] and Riftwalker.ready then
  local o=Riftwalker.icon(p,riftIcons[key])
  o.Position=pos(x+s/2,y+s/2)
  o.Size=pos(s,s)
  o.ZIndex=4
  return o
 end
 if (key=="ChainLightning" or key=="StaticField" or key=="Thunderclap") and StormCaller.ready then
  local o=StormCaller.icon(p,if key=="ChainLightning" then 3 elseif key=="StaticField" then 1 else 2)
  o.Position=pos(x+s/2,y+s/2)
  o.Size=pos(s,s)
  o.ZIndex=4
  return o
 end
 if key=="RallyFrontAtStart" and Drummer.ready then
  local o=Drummer.icon(p,3)
  o.Position=pos(x+s/2,y+s/2)
  o.Size=pos(s,s)
  o.ZIndex=4
  return o
 end
 if (key=="Swarm" or key=="PoisonHeals") and Beekeeper.ready then
  local o=Beekeeper.icon(p,if key=="Swarm" then 1 else 3)
  o.Position=pos(x+s/2,y+s/2)
  o.Size=pos(s,s)
  o.ZIndex=4
  return o
 end
 if key=="RibbonDance" and Acrobat.ready then
  local o=Acrobat.icon(p,1)
  o.Position=pos(x+s/2,y+s/2)
  o.Size=pos(s,s)
  o.ZIndex=4
  return o
 end
 local which=({GlacierCut=1,IceArmor=2,FrostStance=3})[key]
 if which and FrostKnight.ready then
  local o=FrostKnight.icon(p,which)
  o.Position=pos(x+s/2,y+s/2)
  o.Size=pos(s,s)
  o.ZIndex=4
  return o
 end
 local o=UIKit.icon(if UIKit.hasIcon(key) then key else "Passive",{Position=pos(x,y),Size=pos(s,s),ZIndex=4})
 o.Parent=p
 return o
end
local function hit(p,name,x,y,w,h,cb,z)
 local b=make("TextButton",p,name,z or 7,{Position=pos(x,y),Size=pos(w,h),Text="",AutoButtonColor=false})
 if cb then b.Activated:Connect(function() Motion.pressed=b cb() end) else b.Selectable=false end
 return b
end
local function action(p,name,title,ico,x,y,w,h,cb,style)
 style=if not cb then "Disabled" else style or "Quiet"
 local b=hit(p,name,x,y,w,h,cb)
 local plate=picture(b,style.."_Rest",0,0,w,h,1)
 local s=if phone then math.min(h*.5,w*.2) else math.min(h*.58,w*.24)
 local t=if phone then math.min(h*.48,40) else math.min(h*.42,30)
 if ico=="Campaign" and style=="Gold" then
  local inset=fill(frame(b,"MapSeal",w*.09-4,(h-s)*.46-4,s+8,s+8,2),ink)
  local corner=Instance.new("UICorner")
  corner.CornerRadius=UDim.new(.5,0)
  corner.Parent=inset
 end
 if ico then icon(b,ico,w*.09,(h-s)*.46,s) end
 local margin=if ico then w*.1+s else w*.08
 label(b,title,margin,(h-t)*.45,w*(if phone then .97 else .93)-margin,t,if style=="Gold" or style=="Aqua" then ink else white)
 if cb then
  -- Keep both button states available while the control is mounted.
  local resting=plate.ImageContent
  local id=style.."_Pressed"
  local r=index.Rects[id]
  local pressed,release=region(r[1],id,r)
  plate.Destroying:Once(release)
  local function skin(key)
   plate.ImageContent=if key=="_Pressed" then pressed else resting
  end
  b.MouseButton1Down:Connect(function() skin("_Pressed") end)
  b.MouseButton1Up:Connect(function() skin("_Rest") end)
  b.MouseLeave:Connect(function() skin("_Rest") end)
 end
 return b
end
local function chip(p,key,s,x,y,w)
 picture(p,"Coin_bar",x,y,w,59,2)
 icon(p,key,x+6,y+5,48)
 if phone then label(p,s,x+50,y+12,w-57,34) else label(p,s,x+54,y+14,w-65,28) end
end
local function arrow(p,name,x,y,right,cb)
 local more=if phone then 10 else 0 -- a wider tap area around the same arrow
 local b=hit(p,name,x-more,y-more,79+2*more,85+2*more,cb)
 picture(b,if right then "Next" else "Arrow",15+more,18+more,48,48,2)
end
local function section(p,title,x,y,w)
 label(p,title,x,y,w*.45,31,white,true,true)
 fill(frame(p,"Rule",x+w*.45,y+16,w*.55,2),mist,.73)
end
-- Stage stars: n of 3 lit, each s wide, left to right from x. Unearned stars are dark.
local function starRow(p,n,x,y,s)
 for i=1,3 do
  local star=picture(p,"Star",x+(i-1)*(s+3),y,s,s,4)
  if i>n then star.ImageColor3=Color3.fromHex("3A4060") star.ImageTransparency=.2 end
 end
end
local function clone(t)
 return {Front=table.clone(t.Front),Back=table.clone(t.Back)}
end
local function rowOf(t,id)
 for _,r in {"Front","Back"} do if table.find(t[r],id) then return r end end
end
local function rowList(t)
 local list=table.clone(t.Front)
 for _,id in t.Back do table.insert(list,id) end
 return list
end
local function art(p,id,w,h)
 local k="Card"..id
 if index.Rects[k] then picture(p,k,0,0,w,h,1) else
  picture(p,"Blank"..Heroes[id].rarity,0,0,w,h,1)
  SketchCard.draw(p,Heroes[id].rarity,{x=w*.08,y=h*.1,w=w*.84,h=h*.62,z=1})
 end
end

-- The hub uses the same icons and battle state as the field.
local Tower=require(Shared.Progression.Tower)
local SeasonClock=require(Shared.Progression.SeasonClock)
local Expeditions=require(Shared.Progression.Expeditions)
local Boss=require(Shared.Progression.BossChallenge)
local WeeklyChallenge=require(Shared.Progression.WeeklyChallenge)
local hex=Color3.fromHex
local function curve(o,r)
 local c=Instance.new("UICorner")
 c.CornerRadius=UDim.new(0,r)
 c.Parent=o
end
local function stroke(o,c,t,alpha)
 local edge=Instance.new("UIStroke")
 edge.Color=c
 edge.Thickness=t
 edge.Transparency=alpha or 0
 edge.Parent=o
 return edge
end
local function blend(o,a,b)
 local g=Instance.new("UIGradient")
 g.Color=ColorSequence.new(hex(a),hex(b))
 g.Rotation=90
 g.Parent=o
end
local function surface(p,name,x,y,w,h,top,bottom,rim,rad,z)
 local f=fill(frame(p,name,x,y,w,h,z or 1),Color3.new(1,1,1))
 curve(f,rad or 22)
 blend(f,top,bottom)
 stroke(f,hex("100D27"),2.5)
 local inside=frame(f,"Inset",3,3,w-6,h-7,1)
 curve(inside,(rad or 22)-3)
 stroke(inside,rim or hex("9891C8"),1.5,.38)
 return f
end
local function chunky(p,s,x,y,w,h,color)
 local a=label(p,s,x,y,w,h,color)
 a.Font=Enum.Font.BuilderSansExtraBold
 stroke(a,hex("140F29"),2,.1)
 return a
end
-- The real Riftfall logo, once its picture is uploaded (IDs in src/first/Loading/Art.luau). x and y are its
-- middle. The star is a picture of its own because the loading screen's star flies up and lands on it.
local function logo(p,x,y,s)
 local first=game:GetService("ReplicatedFirst"):FindFirstChild("First")
 local module=first and first:FindFirstChild("Loading") and first.Loading:FindFirstChild("Art")
 local Art=module and require(module) :: any
 if not Art or Art.Scene.Logo==0 or Art.Scene.Star1==0 then return false end
 local w,h=2172*s,724*s
 make("ImageLabel",p,"Logo",4,{Position=pos(x-w/2,y-h/2),Size=pos(w,h),Image=Art.uri(Art.Scene.Logo)})
 local image,at,size=Art.cell(0)
 local d=640*s
 local star=make("ImageLabel",p,"LogoStar",5,{Position=pos(x+548*s-d/2,y-174*s-d/2),Size=pos(d,d),Image=image,ImageRectOffset=at,ImageRectSize=size})
 local me=game:GetService("Players").LocalPlayer
 local function land() star.ImageTransparency=if me:GetAttribute("Loading") and not Settings.reducedMotion() then 1 else 0 end
 land()
 local link=me:GetAttributeChangedSignal("Loading"):Connect(land)
 star.Destroying:Once(function() link:Disconnect() end)
 return true
end
-- Shows a new player where to go next: a gold frame around the button and an arrow moving beside it.
local function point(b,w,h,side) -- side = where the arrow stands: "left", "right" or "top"
 local glow=frame(b,"Guide",0,0,w,h,5)
 glow.BackgroundTransparency=1
 curve(glow,14)
 stroke(glow,hex("F8D692"),3)
 local x,y=if side=="left" then -76 elseif side=="right" then w+12 else w/2-32,if side=="top" then -74 else h/2-32
 local a=fill(frame(b,"GuideArrow",x,y,64,64,8),ink)
 curve(a,32)
 stroke(a,hex("F8D692"),3)
 local tip=picture(a,if side=="right" then "Arrow" else "Next",9,9,46,46,9)
 if side=="top" then tip.Rotation=90 end
 if Settings.reducedMotion() then return end
 local to=a.Position+(if side=="left" then pos(-16,0) elseif side=="right" then pos(16,0) else pos(0,-16))
 TweenService:Create(a,TweenInfo.new(.55,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut,-1,true),{Position=to}):Play()
end
local function pressable(b)
 local scale=Instance.new("UIScale")
 scale.Parent=b
 b.Position+=pos(b.Size.X.Offset/2,b.Size.Y.Offset/2)
 b.AnchorPoint=Vector2.new(.5,.5)
 b.MouseButton1Down:Connect(function() scale.Scale=.965 end)
 b.MouseButton1Up:Connect(function() scale.Scale=1 end)
 b.MouseLeave:Connect(function() scale.Scale=1 end)
end
local function jewel(p,x,y,size,c)
 local d=fill(frame(p,"Diamond",x-size/2,y-size/2,size,size,4),c)
 d.Rotation=45
end
local drawTitle = require(script:WaitForChild("MoonfallTitle"))
local function deckButton(p,id,txt,key,x,y,w,h,fn,active)
 local b=hit(p,id,x,y,w,h,fn)
 surface(b,"Plate",0,0,w,h,if active then "287D85" else "344969",if active then "124652" else "101A32",if active then mint else hex("DFCA99"),16)
 local size=if txt=="" then math.min(h*.82,w*.8) elseif phone then math.min(h*.6,w*.25) else math.min(h*.72,w*.31)
 icon(b,key,if txt=="" then (w-size)/2 else 14,(h-size)/2,size)
 if txt~="" then label(b,txt,size+20,(h-34)/2,w-size-(if phone then 26 else 32),34,if active then mint else white) end
 pressable(b)
 return b
end

-- The one close button every window uses: the Close icon in the top-right corner (UIKit.closeButton outside the hub).
local function closeX(p,w,fn)
 local b=hit(p,"Close",w-92,14,78,78,fn,9)
 icon(b,"Close",6,6,66)
 pressable(b)
 return b
end

local View={}
function View.new(player,dispatch,battleGui,legacy)
 local gui=Instance.new("ScreenGui")
 gui.Name="RiftfallHubView"
 gui.DisplayOrder=12
 gui.ResetOnSpawn=false
 gui.Enabled=false
 gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
 gui.ScreenInsets=Enum.ScreenInsets.CoreUISafeInsets
 gui.ClipToDeviceSafeArea=false
 gui.Parent=player.PlayerGui
 local screen=frame(gui,"Content",0,0,1,1)
 screen.AnchorPoint=Vector2.new(.5,.5)
 screen.Position=UDim2.fromScale(.5,.5)
 local scale=Instance.new("UIScale")
 scale.Parent=screen
 local bg=fill(hit(gui,"Backdrop",-500,-500,0,0,nil,1),ink)
 bg.Size=UDim2.new(1,1000,1,1000)
 local state,mode,which,stage,result,battle
 local draft,dirty,owned,detail,fromList,folio,filters,all,scroll,dialog
 local width,height,portrait,offset,dense
 local short=false
 local unitsSeen=false
 -- Where a new player should go next, worked out from their progress (Earl, 2026-12-17): Campaign after the
 -- first summon, then Units after clearing 1-3, until they open it or have leveled a hero.
 local function nextStop()
  if battle then return nil end
  if state.stage==1 and not state.campaignDone then
   return if state.firstTenDone or #state.heroes>#Config.StarterHeroes then "campaign" else nil
  end
  if state.stage<4 or state.stage>10 or unitsSeen then return nil end
  for _,h in state.heroes do
   if h.level>1 then return nil end
  end
  return "units"
 end
 local draw
 local overlay              -- the menu button whose window is open over the hub (shop, track, news, codex, claim)
 local shopKey="shop"       -- the shop opened from Shop or from Free Track
 local failed=false
 local still=false          -- set if motion ever errors: the hub then switches screens instantly
 local shown,trip,seen      -- page on screen, running transition, popup already shown
 local heading=1            -- which way the last arrow pointed
 local keep={}              -- leaving objects that a rebuild must not clear
 local scene=HubScene.new() -- the team standing in the chapter scene (campaign page), built once and reused
 local fieldUp=false
 local veilGui=Instance.new("ScreenGui")
 veilGui.Name="RiftfallVeil"
 veilGui.DisplayOrder=13
 veilGui.ResetOnSpawn=false
 veilGui.Enabled=false
 veilGui.ScreenInsets=Enum.ScreenInsets.None
 veilGui.Parent=player.PlayerGui
 local veil=fill(make("Frame",veilGui,"Veil",1,{Size=UDim2.fromScale(1,1),Active=false}),ink)
 local veilTween
 local function dip()
  if still then return end
  if veilTween then veilTween:Cancel() end
  veil.BackgroundTransparency=.08
  veilGui.Enabled=true
  local tween=TweenService:Create(veil,TweenInfo.new(Motion.Veil,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{BackgroundTransparency=1})
  veilTween=tween
  tween.Completed:Connect(function(how)
   if how==Enum.PlaybackState.Completed then veilGui.Enabled=false end
  end)
  tween:Play()
 end
 local function drop(o)
  keep[o]=nil
  o:Destroy()
 end
 -- finished=false when another transition takes over: half-arrived panels leave from where they are.
 local function settle(finished)
  local old=trip
  if not old then return end
  trip=nil
  if old.link then old.link:Disconnect() end
  for _,g in old.ghosts do drop(g) end
  if finished then for _,f in old.release do f() end end
 end
 local function advance()
  for _,f in trip.exits do f(trip.t) end
  for _,f in trip.enters do f(trip.t) end
 end
 local function start()
  if trip.link then return end
  trip.link=RunService.RenderStepped:Connect(function(dt)
   trip.t+=math.min(dt,1/30) -- a slow frame delays the motion instead of skipping it
   advance()
   if trip.t>=trip.length and not held then settle(true) end
  end)
 end
 local function leave(item,dx,dy)
  local g=item.group
  local from,x,y=g.GroupTransparency,g.Position.X.Offset,g.Position.Y.Offset
  g.Interactable=false
  g.Name="Leaving"
  keep[g]=true
  table.insert(trip.ghosts,g)
  table.insert(trip.exits,function(t)
   local e=ease(t/Motion.Exit,Enum.EasingStyle.Quad)
   g.GroupTransparency=from+(1-from)*e
   g.Position=pos(x+dx*e,y+dy*e)
   g.Visible=e<1
  end)
 end
 local function arrive(item,delay,dx,dy)
  local g=item.group
  g:SetAttribute("Page",true) -- so an early tap can send a half-arrived panel away again
  table.insert(trip.release,item.release)
  table.insert(trip.enters,function(t)
   local p=(t-delay)/Motion.Enter
   local far=1-ease(p)
   g.GroupTransparency=1-ease(p/.6,Enum.EasingStyle.Quad)
   g.Position=pos(item.x+dx*far,item.y+dy*far)
  end)
 end
 local function corner(o) -- top-left of a child of the hub canvas
  return o.Position.X.Offset-o.AnchorPoint.X*o.Size.X.Offset,o.Position.Y.Offset-o.AnchorPoint.Y*o.Size.Y.Offset
 end
 local function rect(o) -- any object, in hub units
  local k=screen.AbsoluteSize.X/math.max(1,screen.Size.X.Offset)
  local p=(o.AbsolutePosition-screen.AbsolutePosition)/k
  return {x=p.X,y=p.Y,w=o.AbsoluteSize.X/k,h=o.AbsoluteSize.Y/k}
 end
 local function slides(name) -- the parts an arrow button moves; everything else dissolves in place
  return name=="Portrait" or name:sub(1,6)=="Banner" or name:sub(1,5)=="Empty"
 end
 local borrowed,restore
 local function unmount()
  if not borrowed then return end
  borrowed.Position=restore.position
  borrowed.Size=restore.size
  borrowed.Parent=restore.parent
  borrowed=nil
 end
 local function layout()
  local v=gui.AbsoluteSize
  local bar=game:GetService("GuiService").TopbarInset
  local extra=math.clamp(bar.Max.Y,0,80)
  local narrow=v.X<v.Y+extra
  phone=not narrow and math.min(v.X/2080,(v.Y+extra)/1200)<.45
  -- On a phone the strip under the pages goes (Auto and Speed move to the top row), so everything is drawn larger.
  -- A fight keeps the full height, because the battle screen lines up with it. So do the summon pages.
  short=phone and mode~="battle" and ((mode~="summon" and mode~="banner") or detail~=nil)
  width,height=if narrow then 880 else 2080,if narrow then 2050 elseif short then 1055 else 1200
  screen.Size=pos(width,height)
  local k=math.max(.01,math.min(v.X/width,(v.Y+(if narrow then 0 else extra))/height))
  screen.Position=UDim2.new(.5,0,.5,if narrow then 0 else -extra/2)
  scale.Scale=k
  local left=if narrow then 0 else math.clamp(math.ceil((bar.Min.X+9-(v.X-width*k)/2)/k),30,590)
  -- Where Social ends and the gold chip starts, on the screen: BattleUI fits its turn order between them on phones.
  local from=gui.AbsolutePosition.X+(v.X-width*k)/2
  battleGui:SetAttribute("TopRowFrom",if phone then from+(left+270)*k else nil)
  battleGui:SetAttribute("TopRowTo",if phone then from+(width-536)*k else nil)
  if narrow~=portrait or offset~=left or dense~=phone then
   portrait,offset,dense=narrow,left,phone
   if gui.Enabled and draw then task.defer(function() if gui.Enabled then draw() end end) end
  end
 end
 layout()
 gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
 game:GetService("GuiService"):GetPropertyChangedSignal("TopbarInset"):Connect(layout)
 local function refreshControls()
  if gui.Enabled and not failed then draw() end
 end
 battleGui:GetAttributeChangedSignal("BattleSpeed"):Connect(refreshControls)
 battleGui:GetAttributeChangedSignal("BattleAuto"):Connect(refreshControls)
 battleGui:GetAttributeChangedSignal("CanSurrender"):Connect(refreshControls)
 battleGui:GetAttributeChangedSignal("SurrenderAsk"):Connect(refreshControls)
 battleGui:GetAttributeChangedSignal("CanAttack"):Connect(refreshControls)
 player:GetAttributeChangedSignal("AutoReplay"):Connect(refreshControls) -- campaign auto replay (CampaignAuto.client.luau)
 player:GetAttributeChangedSignal("RiftPass"):Connect(refreshControls) -- bought: the Units page opens saved teams 2 and 3
 player:GetAttributeChangedSignal("AutoNext"):Connect(refreshControls) -- campaign auto next stage
 local function modal(title,body,confirm,fn,explained,paint,tall)
  dialog={title,body,confirm,fn,nil,explained,paint,tall} -- paint draws its own content, in a window this tall
  draw()
 end
 local function askLeave(fn)
  if dirty then
   modal("Save your party?","Your changes to the formation have not been saved.","Save",function()
    local res=dispatch("save",draft)
    if res and res.ok then dirty=false fn()
    else modal("Unable to save",res and res.message or "Try again in a moment.","Leave anyway",function()
     -- The server never answered, so keep trying after leaving: the changes are not lost.
     local late=if res then nil else {team=draft,which=which}
     dirty=false
     fn()
     if late then dispatch("saveLate",late) end
    end) end
   end)
  else fn() end
 end
 local function nav(key,arg)
  askLeave(function() detail=nil folio=nil dispatch(key,arg) end)
 end
 local function back()
  if folio then folio=nil draw()
  elseif detail then detail=nil draw()
  elseif mode=="campaign" and not battle then nav("modes")
  else nav("back") end
 end
 local function change(key,id)
  local res=dispatch(key,id)
  if not res or not res.ok then
   modal("Unable to update",res and res.message or "Try again in a moment.")
   return false
  end
  return true
 end
 -- Levels up on every tap, without a question: the button itself shows the next level and the price.
 local leveling=false
 local function levelButton(p,y,id,x)
  local h=owned[id]
  x=x or 429
  if not h.levelGold then action(p,"LevelUp","Max level","LevelUp",x,y,258,75) return end
  local cores=h.levelCores>0
  local enough=state.gold>=h.levelGold and state.cores>=h.levelCores
  local b=action(p,"LevelUp","","LevelUp",x,y,258,75,if enough then function()
   if leveling then return end
   leveling=true
   local res=dispatch("levelUp",id)
   leveling=false
   if res and not res.ok then modal("Unable to level up",res.message or "Try again in a moment.") end
  end else nil,"Gold")
  local c=if enough then ink else white
  label(b,"Level "..h.level.." → "..(h.level+1),76,6,168,27,c)
  icon(b,"Gold",if cores then 74 else 104,33,32)
  label(b,num(h.levelGold),if cores then 108 else 139,34,if cores then 66 else 90,30,c,true)
  if cores then
   icon(b,"Cores",174,33,32)
   label(b,h.levelCores,209,34,32,30,c,true)
  end
 end
 -- Hero evolution: at max stars the star button becomes Evolve, and picks one option for the hero's role.
 -- Swapping is free, and so is the first pick of a hero who paid for one of the old paths.
 -- Shared by the hero page and the hero card on the Units page.
 local function evolve(id)
  local d,h=Heroes[id],owned[id]
  local options=Evolutions.ByHero[id]
  local dupes,cores=Evolution.cost(id)
  local able=Evolution.unaffordable(id,h,state.cores)==nil
  local step=133 -- room for two full-size lines of text in each row
  local height=#options*step+260
  modal(if h.evo then "Change "..d.name.."'s evolution" else "Evolve "..d.name,"",nil,nil,nil,function(p)
   for i,option in options do
    local mine=h.evo==option.key
    local tall=step-8
    local row=frame(p,"Option"..option.key,40,112+(i-1)*step,696,tall)
    picture(row,"Skill_bar",0,0,696,tall,1)
    label(row,option.name,22,8,470,32,if mine then mint else gold,true)
    local text=label(row,option.text,22,42,490,tall-50,white,true)
    text.Font=Enum.Font.BuilderSansMedium
    text.TextWrapped=true
    text.TextYAlignment=Enum.TextYAlignment.Top
    local limit=Instance.new("UITextSizeConstraint")
    limit.MaxTextSize=27 limit.Parent=text
    action(row,"Pick"..option.key,if mine then "Chosen" else "Choose",nil,524,(tall-70)/2,160,70,
     if mine or not able then nil else function() dialog=nil draw() change("evolve",{id=id,path=option.key}) end,"Gold")
   end
   label(p,if h.evo then "Changing it is free." else string.format("Costs %d spare copies (you have %d) and %d Rift Cores (you have %s).",dupes,h.dupes,cores,num(state.cores)),40,height-152,696,28,if able then mist else gold)
  end,height)
 end
 -- The passive at every star, from the hero page and the hero card on the Units page.
 local function passiveStars(id)
  modal(Heroes[id].name.."'s passive","",nil,nil,nil,function(p)
   PassiveStars.paint(p,{label=label,picture=picture,hit=hit,colors={gold=gold}},Heroes[id],owned[id])
  end,PassiveStars.HEIGHT)
 end
 local function selectHero(id,list)
  fromList=list
  detail=id
  draw()
 end
 local function place(id,row)
  local t=clone(draft)
  local old=rowOf(t,id)
  if old then table.remove(t[old],table.find(t[old],id)) end
  if row then table.insert(t[row],id) end
  if not Rules.validTeam(t,owned,state.slots,true) then
   modal("Check your formation","Remove a hero to free a slot. The front row holds two heroes and the back row holds three.")
   return
  end
  draft=t dirty=true detail=nil draw()
 end
 local function control(key)
  local controls=battleGui:FindFirstChild("HubControls")
  if controls then controls:Fire(key) end
 end
 local function controls(p,x,y,w,h)
  local auto=battleGui:GetAttribute("BattleAuto")==true
  local speed=battleGui:GetAttribute("BattleSpeed") or 1
  deckButton(p,"Auto","Auto: "..(if auto then "ON" else "OFF"),"Auto",x,y,w,h,function() control("Auto") end,auto)
  deckButton(p,"Speed","Speed: "..speed.."x","Speed",x+w+16,y,w,h,function() control("Speed") end,speed>1)
  -- In a fight: Surrender above Speed (BattleUI asks for a second tap). On a page opened mid-fight: the way back.
  local up=if short then y else y-h-8
  if mode=="battle" then
   if battleGui:GetAttribute("CanAttack") then
    action(p,"Attack","Attack","Attack",x,up,w,h,function() control("Attack") end,"Gold")
   end
   if battleGui:GetAttribute("CanSurrender") then
    local asking=battleGui:GetAttribute("SurrenderAsk")==true
    deckButton(p,"Surrender",if asking then "Tap again" else "Surrender","End",x+w+16,up,w,h,function() control("Surrender") end,asking)
   end
  elseif battle then
   -- On phones it fills the room between Social, which moves with Roblox's own buttons, and Auto.
   local wide=if short then math.min(420,x-32-(offset+270)) else 2*w+16
   action(p,"BackToBattle",if wide<300 then "Battle" else "Back to battle","Attack",if short then x-16-wide else x,up,wide,h,function() dispatch("back") end,"Gold")
  end
 end
 local function launch(key)
  if key=="claim" then
   -- The Rewards page (RewardsUI.client.luau) holds daily tasks, the login calendar and offline rewards.
   local rewardsGui=player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("RewardsGui")
   local openRewards=rewardsGui and rewardsGui:FindFirstChild("OpenRewards")
   if openRewards and openRewards:IsA("BindableFunction") then
    task.spawn(function() openRewards:Invoke("daily") end)
    return
   end
   local r=dispatch("claimOffline")
   if r and r.ok and r.result then modal("Offline rewards",num(r.result.gold).." Gold   •   "..num(r.result.xp).." XP\n"..r.result.minutes.." minutes away")
   else modal("Offline rewards",r and r.message or "Try again in a moment.") end
  elseif key=="social" and player.PlayerGui:FindFirstChild("OpenSocial") then
   (player.PlayerGui:FindFirstChild("OpenSocial") :: BindableEvent):Fire() -- friends and guilds window (SocialUI)
  elseif key=="social" then
   local names={}
   for _,user in game:GetService("Players"):GetPlayers() do
    if user~=player then table.insert(names,user.DisplayName.."   @"..user.Name) end
   end
   table.sort(names)
   local count=#names
   local text=if count==0 then "You're the only player here right now." else table.concat(names,"\n",1,math.min(count,5))
   if count>5 then text..="\n+"..(count-5).." more" end
   modal("Other players here  •  "..count,text)
  elseif key==mode and detail then detail=nil folio=nil draw()
  elseif key~=mode or battle then nav(key) end
 end
 local function menu()
  local title=if folio then "Base card" elseif detail then "Hero details" elseif mode=="units" then "Party settings" elseif mode=="campaign" then "Campaign" elseif mode=="modes" then "Modes" elseif mode=="summon" then "Summon" else "Event"
  local x=if portrait then 0 else 240
  local panelW=if portrait then 880 else 1600
  local sx=if portrait then 4 else offset
  local toolWidth=if portrait then 76 else 124
  local step=toolWidth+(if portrait then 8 else 22)
  local left=if portrait then sx+step*2 else math.max(506,sx+step*2)
  local right=if portrait then 873 else 1515
  local titleH=if portrait then 72 elseif short then 112 else 120
  if short then right=1040 end -- Auto and Speed, or the way back to a fight, sit right of the title
  if mode~="battle" and not (short and battle) then -- in a fight the turn banner sits there
   local brand=surface(screen,"Banner",left,if portrait then 4 else 8,right-left,titleH,"34315D","171936",hex("F8D692"),16,3)
   drawTitle(brand,right-left,titleH)
  end
  local toolY=if portrait then 4 else 23
  local toolH=if portrait then 72 else 88
  deckButton(screen,"Settings","","Settings",sx,toolY,toolWidth,toolH,function()
   local open=script.Parent:FindFirstChild("OpenSettings") -- SettingsUI.client.luau, with Auto retry and Auto next
   if open then open:Fire() end
  end)
  deckButton(screen,"GoSocial","","Social",sx+step,toolY,toolWidth,toolH,function() launch("social") end)
  local cw=if portrait then 170 else 171
  local walletX=if portrait then 4 else width-3*cw-23
  -- Gold and gems only until the player has earned Rift Cores (Earl, 2026-12-22). Two chips keep to the right edge.
  local money=if state.coresKnown then {"Gold","Gems","Cores"} else {"Gold","Gems"}
  local chipX=if portrait then walletX else walletX+(3-#money)*cw
  for i,key in money do
   chip(screen,key,num(state[string.lower(key)]),chipX+(i-1)*cw,if portrait then 83 else 10,cw-6)
  end
  local xpW=if portrait then 354 else 3*cw-6
  local xp=surface(screen,"Experience",if portrait then 519 else walletX,if portrait then 91 else 79,xpW,44,"252442","11142F",hex("736E9E"),15,3)
  local amount=math.clamp(state.xpInLevel/math.max(1,state.xpPerLevel),0,1)
  local progress=fill(frame(xp,"Progress",4,4,math.floor((xpW-8)*amount),36),hex("389FC4"))
  curve(progress,11)
  icon(xp,"XP",4,0,44)
  chunky(xp,"Level "..state.level.."    "..num(state.xpInLevel).." / "..num(state.xpPerLevel).." XP",48,6,xpW-62,30)
  -- Shop and News (NewsUI) and Codex (CodexUI) are windows: they listen on these events.
  local function openShop(key,page)
   shopKey=key
   local open=player.PlayerGui:FindFirstChild("OpenFromHub",true)
   if open and open:IsA("BindableEvent") then open:Fire(page) end
  end
  local function openWindow(event)
   local open=player.PlayerGui:FindFirstChild(event)
   if open and open:IsA("BindableEvent") then open:Fire() end
  end
  -- key, button, caption, icon, window. Five on each side (Gabr).
  local navs={
   {"modes","Modes"},{"units","Units"},
   {"shop","Shop",nil,nil,function() openShop("shop") end},
   {"track","Track","Free Track","SeasonPass",function() openShop("track","Track") end},
   {"news","News",nil,if UIKit.hasIcon("News") then "News" else "Info",function() openWindow("OpenNews") end},
   {"events","Events"},{"campaign","Campaign"},{"summon","Summon"},{"claim","Rewards"},
   {"codex","Codex",nil,if UIKit.hasIcon("Codex") then "Codex" else "Index",function() openWindow("OpenCodex") end}
  }
  if portrait then
   UIKit.ribbon(screen,"MobileRibbon",pos(2,1799),pos(876,136),#navs,true,2)
  else
   UIKit.ribbon(screen,"LeftRibbon",pos(31,183),pos(170,800),5,false,2)
   UIKit.ribbon(screen,"RightRibbon",pos(1879,183),pos(170,800),5,false,2)
  end
  if mode=="units" and state.stage>=4 then unitsSeen=true end
  local goal=nextStop()
  local dots=NavAlerts.compute(state,workspace:GetServerTimeNow()) -- Update 1: something waiting on that page
  for i,pair in navs do
   local key,id=pair[1],pair[2]
   local active=if overlay then key==overlay else key==mode or (key=="modes" and (mode=="tower" or mode=="boss" or mode=="duo" or mode=="expeditions" or mode=="weekly")) or (key=="events" and (mode=="winter" or mode=="banner"))
   local west=i<=5
   local w=if portrait then 876/#navs else 170
   local h=if portrait then 136 else 160
   local nx=if portrait then 2+(i-1)*w elseif west then 31 else 1879
   local ny=if portrait then 1799 else 183+(if west then i-1 else i-6)*h
   local b=hit(screen,"Go"..id,nx,ny,w,h,pair[5] or function() launch(key) end)
   local padX,padY=if portrait then 6 else 5,if portrait then 6 else 11
   local face=fill(frame(b,"Selection",padX,padY,w-2*padX,h-2*padY,1),Color3.new(1,1,1))
   curve(face,12)
   blend(face,"BD9852","EBC15C")
   face.BackgroundTransparency=if active then .78 else .89
   stroke(face,hex("EACA80"),if active then 1.6 else 1,if active then 0 else .54)
   face.Visible=active
   if active then
    jewel(b,padX,h/2,12,gold)
    jewel(b,w-padX,h/2,12,gold)
   else
    local function highlight() face.Visible=true end
    local function unhighlight() face.Visible=false end
    b.MouseEnter:Connect(highlight)
    b.MouseLeave:Connect(unhighlight)
    b.SelectionGained:Connect(highlight)
    b.SelectionLost:Connect(unhighlight)
   end
   local size=if portrait then 74 else 84
   local cy=if portrait then 49 else 63
   icon(b,pair[4] or id,(w-size)/2,cy-size/2,size)
   local ty=if portrait then 102 else 124
   local caption=label(b,pair[3] or id,if phone then 4 else 9,ty-14,if phone then w-8 else w-18,28,if active then hex("F9D893") else hex("FFF3D8"))
   caption.Font=Enum.Font.BuilderSansMedium
   local rewardsGui=player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("RewardsGui")
   if (key=="claim" and ((state.offline and state.offline.minutes>=1) or (rewardsGui and rewardsGui:GetAttribute("HasClaim")==true))) or (dots[key] and not active) then
    local dot=fill(frame(b,"Ready",w-37,21,18,18,8),mint)
    curve(dot,12) stroke(dot,ink,2)
   end
   pressable(b)
   if key==goal and key~=mode then point(b,w,h,if portrait then "top" elseif west then "right" else "left") end
  end
  if portrait then controls(screen,429,1951,211,84)
  elseif short then controls(screen,1056,16,224,100)
  else controls(screen,1576,1090,233,94) end -- the second row (Attack, Surrender, Back to battle) clears the sidebar
  if not legacy[mode] and mode~="battle" and (folio or mode~="units") then
   local barY,barH=if phone then 136 else 153,if phone then 106 else 86
   local header=surface(screen,"PageBar",x,barY,panelW,barH,"2A2C4C","151932",hex("857E86"),13,3)
   -- Back sits at the top left on every page (Gabr), then the page's icon and title, and Help at the right.
   action(header,"Back",if battle and not detail then "Back to battle" else "Back","Back",6,6,271,barH-9,back)
   icon(header,if detail then "Units" elseif mode=="campaign" then "Campaign" elseif mode=="modes" then "Modes" elseif mode=="summon" then "Summon" elseif mode=="units" then "Units" else "Events",296,(barH-66)/2,65)
   label(header,title,377,(barH-48)/2,panelW-480,46,gold,true,true)
   local help=hit(header,"Help",panelW-96,3,84,barH-6,function()
    modal(title,if detail then Heroes[detail].rowBuffText elseif mode=="units" then "Select a hero to assign a row. Save your party before leaving." elseif mode=="summon" then "Each draw advances the guarantee counters. Pulling that rarity or better resets its counter." elseif mode=="modes" then "Clear campaign stages to unlock the Tower and Boss Challenge." else "Select the stage name to choose a stage. Select a hero to see skills and stats.")
   end)
   picture(help,"Help",12,(barH-66)/2,58,58,1)
  end
 end
 -- The rotating featured heroes. tickFeatured updates the countdown on the open Summon page.
 local tickFeatured
 -- Every hero's odds in three columns. A phone gets taller rows that scroll.
 local function oddsRows(p,list,top,room,special)
  local rows=math.ceil(#list/3)
  local step=math.min(40,room/rows)
  local left=44
  if phone and step<36 then
   step=36
   p=make("ScrollingFrame",p,"OddsList",5,{Position=pos(left,top),Size=pos(710,room),CanvasSize=pos(0,rows*step),BackgroundTransparency=1,
    BorderSizePixel=0,ScrollBarThickness=6,ScrollBarImageColor3=gold,ScrollingDirection=Enum.ScrollingDirection.Y})
   left,top=0,0
  end
  for i,o in list do
   local x,y=left+(i-1)//rows*234,top+(i-1)%rows*step
   label(p,Heroes[o.id].name,x,y,136,step*.8,if o[special] then gold else colors[o.rarity],true)
   label(p,string.format("%.3f%%",o.chance),x+140,y,76,step*.8,if o[special] then gold else white)
  end
 end
 local function oddsForEach()
  modal("Odds for each hero","",nil,nil,nil,function(p)
   local now=workspace:GetServerTimeNow()
   local list=Featured.heroOdds(now)
   label(p,"Featured: "..Featured.names(Featured.current(now))..". Up next: "..Featured.names(Featured.upNext(now)),40,112,696,25,gold)
   oddsRows(p,list,145,270,"featured")
   label(p,"Chance per summon, rounded. Together exactly 100%. Guarantees come on top.",40,421,696,22,mist)
  end)
 end
 -- Where the space right of Roblox's own top-left buttons starts, for something drawn at height y. 0 when
 -- they don't reach down that far.
 local function barEnd(y)
  local bar=game:GetService("GuiService").TopbarInset
  return if portrait or y*scale.Scale>=bar.Max.Y then 0 else offset
 end
 local showLast=false
 local function summon()
  local now=workspace:GetServerTimeNow()
  local stars=Featured.current(now)
  local ids,chances={},{}
  for _,tier in Config.Featured.rarities do
   if stars[tier] then table.insert(ids,stars[tier]) end
  end
  for _,entry in Featured.heroOdds(now) do
   if entry.featured then chances[entry.id]=entry.chance end
  end
  local pulls=dispatch("lastPull")
  if #pulls==0 then showLast=false end
  local function purchase(count,cost)
   if state.gems<cost then
    modal("Not enough gems","You need "..num(cost-state.gems).." more gems for this summon.")
    return
   end
   -- Guard just told a new player to tap this, so the guided first summon needs no second tap.
   local guided=battleGui:GetAttribute("Tutorial")==true
   -- Confirm the same rotation that was drawn, even if the hour turns while the dialog is open.
   local summary="Spend "..num(cost).." gems? You have "..num(state.gems)..".\nFeatured: "..Featured.names(stars)
   local function confirm()
    local res=dispatch("summonPull",{count=count,featured=stars})
    if not res or not res.ok then modal("Summon",res and res.message or "Please try again in a moment.") end
   end
   if guided then
    confirm()
    return
   end
   modal("Summon "..count.."?", "", "Summon", confirm, nil, function(p)
    local body=label(p,summary,41,124,694,87,white)
    body.TextWrapped=true
    label(p,"Base odds per summon",32,236,712,31,gold)
    local step=700/#Config.RarityOdds
    for i,entry in Config.RarityOdds do
     local x=38+(i-1)*step
     icon(p,entry.rarity,x+(step-48)/2,285,48)
     label(p,entry.rarity,x,340,step,25,white)
     label(p,entry.chance.."%",x,377,step,30,colors[entry.rarity])
    end
   end)
  end
  local countdown=Observatory({
   frame=frame,fill=fill,label=label,icon=icon,hit=hit,curve=curve,stroke=stroke,chip=chip,
   action=action,picture=picture,art=art,sketch=SketchCard.draw,num=num,colors=colors,
   heroes=Heroes,config=Config,hasPicture=function(id) return index.Rects[id]~=nil end,
   isNew=NewHeroes.isNew,newTag=TeamBuilder.newTag,
  },{
   screen=screen,width=width,height=height,portrait=portrait,still=still,battle=battle,barEnd=barEnd(116),
   now=now,state=state,ids=ids,chances=chances,pulls=pulls,history=showLast,
   odds=oddsForEach,purchase=purchase,inspect=selectHero,
   last=function() showLast=true draw() end,
   back=function() if showLast then showLast=false draw() else back() end end,
  })
  if countdown then
   tickFeatured=function()
    if countdown.Parent then countdown.Text="Changes in  "..Featured.clock(workspace:GetServerTimeNow()) end
   end
   tickFeatured()
  end
 end
 -- The event banner (Frostfall Banner): the Summon page with the event's title, currency, odds and winter theme.
 local function winterBanner()
  local EventTower=require(Shared.Progression.EventTower)
  local event=require(Shared.Events).get(state.winter.id)
  local w,money=state.winter,event.currency
  local chips=EventTower.rarityOdds(event)
  local chances={}
  for _,o in EventTower.heroOdds(event) do
   if o.event then chances[o.id]=o.chance end
  end
  local function percent(n) return (string.format("%.3f",n):gsub("0+$",""):gsub("%.$","")).."%" end
  local function odds()
   modal("Odds for each hero","",nil,nil,nil,function(p)
    local list=EventTower.heroOdds(event)
    -- Two lines each, so they stay readable on a phone.
    local intro=label(p,"Each pull: "..percent(chips[1].chance).." "..event.banner.heroCaption..", otherwise a normal summon. No guarantee on event heroes.",40,107,696,44,gold)
    intro.TextWrapped=true
    oddsRows(p,list,155,250,"event")
    local more=EventTower.featuredNames(event)
    local note=label(p,"Chance per pull, rounded. Together exactly 100%. "..(if more then "Normal pulls favor "..more.." and count" else "Normal pulls count").." toward your guarantees.",40,405,696,44,mist)
    note.TextWrapped=true
   end)
  end
  local function purchase(count,cost)
   if w.bells<cost then
    modal("Not enough "..money.many,"You need "..num(cost-w.bells).." more "..money.many.." for this pull.")
    return
   end
   modal("Pull "..count.."?","","Pull",function()
    local res=dispatch("winterPull",count)
    if not res or not res.ok then modal(event.banner.name,res and res.message or "Please try again in a moment.") end
   end,nil,function(p)
    local body=label(p,"Spend "..num(cost).." "..money.many.."? You have "..num(w.bells)..".",41,124,694,87,white)
    body.TextWrapped=true
    label(p,"Odds per pull",32,236,712,31,gold)
    local step=700/#chips
    for i,c in chips do
     local x=38+(i-1)*step
     if c.rarity~="Event" then icon(p,c.rarity,x+(step-48)/2,285,48) end
     label(p,if c.rarity=="Event" then "Event" else c.rarity,x,340,step,25,white)
     label(p,percent(c.chance),x,377,step,30,if c.rarity=="Event" then gold else colors[c.rarity])
    end
   end)
  end
  local pulls=dispatch("winterLastPull") or {}
  if #pulls==0 then showLast=false end
  local countdown=Observatory({
   frame=frame,fill=fill,label=label,icon=icon,hit=hit,curve=curve,stroke=stroke,chip=chip,
   action=action,picture=picture,art=art,sketch=SketchCard.draw,num=num,colors=colors,
   heroes=Heroes,config=Config,hasPicture=function(id) return index.Rects[id]~=nil end,
   isNew=NewHeroes.isNew,newTag=TeamBuilder.newTag,
  },{
   screen=screen,width=width,height=height,portrait=portrait,still=still,battle=battle,barEnd=barEnd(116),
   now=workspace:GetServerTimeNow(),state=state,ids=w.heroes,chances=chances,pulls=pulls,history=showLast,
   odds=odds,purchase=purchase,inspect=selectHero,
   last=function() showLast=true; draw() end,
   back=function() if showLast then showLast=false; draw() else back() end end,
   banner={title=event.banner.name,heading="W I N T E R   E V E N T",money=w.bells,costs={[1]=w.pullCost,[10]=w.tenCost},
    normal=100-chips[1].chance,featured=EventTower.featuredNames(event),theme=require(script.Parent:WaitForChild("WinterTheme"))},
  })
  if countdown then
   local left=math.max(0,(w.ends or 0)-workspace:GetServerTimeNow())
   countdown.Text=if w.ends then string.format("Ends in  %dd %dh",left//86400,left%86400//3600) else money.label..": "..num(w.bells)
  end
 end
 local function modes()
  -- Four cards a row; the last row is filled with "Coming soon!" and the grid scrolls when it grows (Gabr).
  local entries={
   {"DailyChallenge","Daily Challenge","A new fight every day. Pick your team from today's heroes.",true,"","dailyChallenge","3C5A2F","C8F0A0","Rewards"},
   {"WeeklyChallenge","Weekly Challenge","One fight, two rules, new every Monday. Win in the fewest rounds.",state.weeklyOpen,"Clear stage "..Campaign[WeeklyChallenge.UNLOCK_STAGE].name,"weekly","5A2F3C","FFB0C0","Events"},
   {"Tower","Tower","Face stronger enemies on every floor.",state.towerOpen,"Clear stage "..Campaign[Tower.UNLOCK_STAGE].name,"tower","394D84","9FC7FF","Tower"},
   {"DuoTower","Duo Tower","Team up with a friend. Bring five heroes each.",state.duoOpen,"Clear stage "..Campaign[Tower.UNLOCK_STAGE].name,"duo","483B74","D4B1FF","DuoTower"},
   {"BossChallenge","Boss Challenge","Fight for a chance to win Timekeeper shards.",state.bossOpen,"Clear stage "..Campaign[BossChallenge.UNLOCK_STAGE].name:gsub(" Boss",""),"boss","68384F","FFAB91","BossChallenge"},
   {"Expeditions","Expeditions","Match heroes to missions for extra rewards.",state.expeditionsOpen,"Clear stage "..Campaign[Expeditions.UNLOCK_STAGE].name:match("^%d+%-%d+"),"expeditions","2F5A3C","A8E6A0",if UIKit.hasIcon("Expeditions") then "Expeditions" else "Inventory"}
  }
  local perRow=if portrait then 2 else 4
  while #entries%perRow~=0 do table.insert(entries,{"ComingSoon","Coming soon!","New modes are on the way.",false,"Coming soon!",nil,"394D84","9FC7FF","Lock"}) end
  local gap=20
  local w=if portrait then 418 else 385
  local h=372
  local listW,listH=if portrait then 872 else 1600,if portrait then 1500 else 784
  local list=make("ScrollingFrame",screen,"ModesGrid",3,{Position=pos(if portrait then 4 else 240,253),Size=pos(listW,listH),
   BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=8,ScrollingDirection=Enum.ScrollingDirection.Y,
   CanvasSize=pos(0,math.ceil(#entries/perRow)*(h+gap)),ScrollBarImageColor3=gold})
  for i,e in entries do
   local x,y=((i-1)%perRow)*(w+gap),math.floor((i-1)/perRow)*(h+gap)
   local function enter()
    if not e[6] then return end
    if e[4] then nav(e[6])
    else modal(e[2],e[5].." in Campaign to unlock this mode.","Campaign",function() nav("campaign") end) end
   end
   local b=hit(list,"Mode"..e[1],x,y,w,h,if e[6] then enter else nil)
   local rim=hex(e[8])
   local card=surface(b,"Card",0,0,w,h,"243456","0B142A",gold,22)
   local tint=fill(frame(card,"Veil",4,4,w-8,170,3),hex(e[7]))
   curve(tint,18)
   local fade=Instance.new("UIGradient")
   fade.Rotation=90
   fade.Transparency=NumberSequence.new(.3,1)
   fade.Parent=tint
   local mid=w/2
   local round=if phone then 104 else 140 -- a smaller crest on phones leaves room for larger text
   local seal=fill(frame(b,"Crest",mid-round/2,if phone then 12 else 16,round,round,2),ink,.38)
   curve(seal,round/2) stroke(seal,rim,2,.16)
   icon(b,e[9],mid-(round-24)/2,if phone then 24 else 24,round-24)
   label(b,e[2],14,if phone then 118 else 164,w-28,if phone then 46 else 40,white,false,true)
   local desc=label(b,e[3],if phone then 14 else 22,if phone then 164 else 206,if phone then w-28 else w-44,if phone then 88 else 52,mist)
   desc.TextWrapped=true
   desc.Font=Enum.Font.BuilderSansMedium
   local limit=Instance.new("UITextSizeConstraint")
   limit.MaxTextSize=if phone then 31 else 24 limit.Parent=desc
   do
    local status=if not e[4] then e[5]
     elseif e[6]=="tower" then "Best floor  "..state.towerBest
     elseif e[6]=="duo" then "Season floor  "..(state.duoSeasonBest or 0)
     elseif e[6]=="expeditions" then "Away  "..#state.expeditions.away
     elseif e[6]=="boss" then "Shards  "..state.shards.." / "..Boss.SHARDS_NEEDED
     elseif e[6]=="weekly" then "Week "..state.weekly.week
     else "New every day"
    local reset=e[4] and (e[6]=="tower" or e[6]=="duo") and SeasonClock.text(workspace:GetServerTimeNow()) -- Update 1
    if reset then label(b,reset,22,h-112,w-44,24,mint).Name="SeasonClock" end
    local bar=frame(b,"Status",16,h-86,w-32,70,4)
    picture(bar,if e[4] then "Gold_Rest" else "Quiet_Rest",0,0,w-32,70,1)
    icon(bar,if e[4] then "Attack" else "Lock",16,13,44)
    label(bar,status,66,17,w-112,34,if e[4] then ink else gold)
    if e[6] then pressable(b) end
   end
  end
 end
 -- What an enemy does, in its own words, for the window a tap opens.
 local function enemySkills(d)
  local lines={}
  if d.passive.id~="None" then table.insert(lines,d.passive.text) end
  for _,ability in d.abilities do table.insert(lines,ability.name..": "..ability.text) end
  return if #lines>0 then table.concat(lines,"\n") else "No special skills, only normal attacks."
 end
 -- at = the campaign stage the enemies belong to. small = no names under the portraits, and that size at most (Units page).
 local function enemies(p,list,x,y,w,st,at,small)
  local size=math.min(small or 106,(w-14*(#list-1))/#list)
  for i,id in list do
   local d=Enemies[id]
   local name=if id=="Boss" and st.name then Story.bossName(at) or d.name else d.name
   local b=hit(p,"Enemy"..i,x+(i-1)*(size+14),y,size,if small then size else size+42,function()
    modal(name,math.floor(d.hp*(st.hpScale or st.scale)).." HP      "..math.floor(d.atk*st.scale).." ATK      "..d.spd.." SPD\n\n"..enemySkills(d))
   end)
   local face=Shortlist.enemies[id]
   if face and face.ready then
    -- Its battle art, so it looks the same here as in the fight.
    local tile=picture(b,if id=="Boss" then "TokenLegendary" else "TokenCommon",0,0,size,size,1)
    tile.ImageColor3=(d.color or ink):Lerp(white,.55)
    local art=frame(b,"Face",0,0,size,size,2)
    face.icon(art,0,.86)
   elseif index.Rects["Enemy"..id] then picture(b,"Enemy"..id,0,0,size,size,1)
   else
    local tile=picture(b,if id=="Boss" then "TokenLegendary" else "TokenCommon",0,0,size,size,1)
    tile.ImageColor3=(d.color or ink):Lerp(white,.55)
    icon(b,({Mender="Heal",Shieldbearer="Shield",Brute="ATK",Lurker="JumpToBack",Spitter="Poison",Boss="BossChallenge"})[id] or "Attack",7,7,size-14)
   end
   if not small then label(b,name,if phone then -6 else 0,size+7,if phone then size+12 else size,24) end
  end
 end
 local function chooseStage(i)
  if i<1 then return end
  if i>#Campaign then modal("More chapters coming soon","This is the end of the campaign for now. You can replay any stage you have cleared.") return end
  if i>state.stage then modal("Stage locked","Clear the previous stage to unlock this fight.") return end
  dialog=nil dispatch("stage",i)
 end
 local function campaign(l,r)
  local st=Campaign[stage]
  local pay=st.rewards
  label(l,"YOUR PARTY",44,48,332,31,white,true)
  -- The team itself stands in the chapter scene under this panel (HubScene, placed in paint).
  local list=rowList(state.team)
  picture(l,"Coin_bar",676,38,149,51,2)
  label(l,#list.." / "..state.slots,676,47,149,30,mint)
  if #list==0 then label(l,"No heroes in your party yet.",130,330,600,40,mist) end
  action(l,"EditParty","Edit party","EditTeam",42,664,246,78,function() nav("units") end)
  local msg=label(l,if result=="" then "Select a hero to view their skills." else result,310,657,if Results.last then 290 else 510,81,white,true)
  if Results.last then action(l,"LastBattle","Last battle","Info",606,664,222,78,Results.reopen) end
  msg.TextScaled=false msg.TextSize=if phone then 30 else 23 msg.TextWrapped=true msg.Font=Enum.Font.BuilderSansMedium msg.RichText=true
  picture(r,"Stage_panel",34,18,668,738,1)
  label(r,"CHAPTER "..st.name:match("^%d+").."   /   "..(Story.place(Fields.chapter(stage)) or "Campaign"),115,60,505,28,gold)
  arrow(r,"PreviousStage",79,93,false,function() chooseStage(stage-1) end)
  label(r,Story.stageTitle(stage),157,101,419,59,white,false,true)
  hit(r,"Stages",155,52,420,126,function() dialog={chapter=Fields.chapter(stage)} draw() end)
  -- Stage stars: best so far, and the three goals (StageStars.luau).
  local goals=frame(r,"StageStars",94,if phone then 164 else 166,545,28)
  starRow(goals,state.stageStars and state.stageStars.stages[StageStars.key(stage)] or 0,0,1,26)
  -- On a phone the goals take two lines, and the enemies and rewards sit a little lower.
  label(goals,StageStars.goalText(st.roundLimit),96,if phone then -2 else 2,449,if phone then 60 else 24,mist,true)
  local down=if phone then 26 else 0
  arrow(r,"NextStage",575,93,true,function() chooseStage(stage+1) end)
  section(r,"Enemies",94,198+down,545)
  enemies(r,rowList(st.enemies),94,249+down*.7,548,st,stage)
  section(r,"Rewards",94,425+down*.4,545)
  local first=stage==state.stage and not state.campaignDone
  local items={{"Gold",num(pay.gold+(if first then pay.firstGold or 0 else 0))},{"XP",if phone then num(pay.xp) else pay.xp.." XP"}}
  if pay.cores>0 then table.insert(items,{"Cores",pay.cores}) end
  table.insert(items,{"Gems",if first then pay.gems else Config.ReplayGems})
  local w=math.min(185,559/#items)
  for i,item in items do chip(r,item[1],item[2],94+(i-1)*w,487,w-10) end
  if first then label(r,"First clear",94+(#items-1)*w,557,w-8,23,gold) end
  if first and pay.firstGold then label(r,"First clear",94,557,w-8,23,gold) end
  local go=action(r,"Fight",if battle then "Back to battle" elseif #rowList(state.team)==0 then "Add heroes" else "Fight!","Attack",177,615,380,94,function() dispatch("fight") end,"Gold")
  if stage==1 and nextStop()=="campaign" then point(go,380,94,"left") end
  if stage==#Campaign and state.campaignDone then label(r,"More chapters coming soon",94,713,545,27,gold) end
 end
 -- The Units page lives in TeamBuilder: the practice fight on the left, heroes and their cards on the right.
 local builder=TeamBuilder.new({make=make,frame=frame,label=label,picture=picture,icon=icon,hit=hit,action=action,chip=chip,arrow=arrow,num=num,colors=colors,enemies=enemies,rowList=rowList,
  hasPicture=function(id) return index.Rects[id]~=nil end},gui,
  function() return battleGui:GetAttribute("BattleSpeed") or 1 end,
  function(id) selectHero(id,rowList(draft)) end)
 -- Another of the mode's three saved teams (Rift Pass). Unsaved changes belong to the team going away, so they are
 -- saved first.
 local function useTeam(n)
  local function switch() change("useTeam",{which=which,n=n}) end
  if dirty then
   modal("Save this team first?","Your changes to team "..(state.teamNumber[which] or 1).." have not been saved.","Save",function()
    if change("save",draft) then
     dirty=false
     switch()
    end
   end)
  else switch() end
 end
 local function team(l,r)
  builder.paint(l,r,portrait,{state=state,owned=owned,which=which,draft=draft,dirty=dirty,detail=detail,list=fromList,all=all,filters=filters,scroll=scroll,
   select=selectHero,heading=function(n) heading=n end,place=place,change=change,levelButton=levelButton,evolve=evolve,passiveStars=passiveStars,modal=modal,nav=nav,back=back,
   filterBy=function(kind,value) if kind then filters[kind]=value end scroll=0 draw() end,
   phone=phone,
   toggleAll=function() all=not all scroll=0 draw() end,
   scrolled=function(y) scroll=y end,
   fill=function(t) draft=t dirty=true draw() end,
   autoFill=function() return dispatch("autoTeam",owned) end,
   pass=player:GetAttribute("RiftPass")==true,useTeam=useTeam,
   preview=function(id) if not gui:FindFirstChild("PyreShowcase") then preview(gui,Heroes[id],owned[id]) end end,
   save=function() if change("save",draft) then dirty=false dispatch("back") end end})
 end
 local function hero(l,r)
  local id=detail
  local d,h=Heroes[id],owned[id]
  local mult=h and h.mult or 1
  local list=fromList
  local function step(n)
   heading=n
   detail=list[((table.find(list,id) or 1)-1+n)%#list+1]
   draw()
  end
  if #list>1 then
   arrow(l,"PreviousHero",40,305,false,function() step(-1) end)
   arrow(l,"NextHero",743,305,true,function() step(1) end)
  end
  local w=340
  local card=frame(l,"Portrait",(860-w)/2,6,w,643)
  art(card,id,w,643)
  picture(card,"Front_flag",24,1,64,81,3)
  label(card,"Lv.\n"..(h and h.level or 1),29,9,54,54,ink)
  icon(card,d.rarity,w-86,14,72)
  local stars=h and h.stars or 1
  for i=1,stars do picture(card,"Star",w/2+34*(i-1-stars/2),449,34,34,4) end
  label(card,d.name,28,487,w-56,57,white,false,true)
  label(card,string.upper(d.rarity.."  •  "..d.class),32,548,w-64,24,colors[d.rarity])
  -- Buttons under the portrait share the row evenly: Preview and Base card (Pyre). Story is on the right, beside Reset.
  local under={}
  if index.Rects["Card"..id] then
   table.insert(under,{"Showcase","Preview","Preview",function()
    if not gui:FindFirstChild("PyreShowcase") then preview(gui,d,h) end
   end})
  end
  if id=="Pyre" then
   table.insert(under,{"BaseCard","Base card","Index",function() folio=true draw() end})
  end
  local bw=math.min(270,(820-20*(#under-1))/math.max(#under,1))
  local bx=(860-(#under*bw+20*(#under-1)))/2
  for i,b in under do
   action(l,b[1],b[2],b[3],bx+(i-1)*(bw+20),674,bw,75,b[4])
  end
  picture(r,"Hero_panel",0,5,729,762,1)
  label(r,string.upper(d.name),48,40,322,30,gold,true)
  label(r,if h then "Lv. "..h.level.."   •   "..num(h.power or Rules.power(id,h)).." power" else "Base stats",348,39,330,30,mist)
  -- An evolved hero shows its option: in the numbers, the passive and the cooldowns.
  local shown=if h and h.evo then Evolutions.def(d,id.."."..h.evo) else d
  for i,a in {{"HP",math.floor(shown.hp*mult)},{"ATK",math.floor(shown.atk*mult)},{"SPD",d.spd}} do
   local x=44+(i-1)*217
   picture(r,"Stats_panel",x,88,208,83,2)
   icon(r,a[1],x+15,106,49)
   label(r,a[1],x+80,if phone then 97 else 99,106,19,mist,true)
   label(r,num(a[2]),x+80,if phone then 128 else 124,118,31,white,true)
  end
  label(r,"Normal attack: 100% of attack   •   "..d.rowBuffText,50,182,628,26,mint,true)
  local skills={{id=shown.passive.id,text=require(Shared.Combat.Effects).passiveText(shown.passive,stars)}}
  for _,a in shown.abilities do table.insert(skills,a) end
  local gap=math.min(100,282/#skills) -- leaves room for the three rows of buttons below
  for i,a in skills do
   local y=225+(i-1)*gap
   local b=hit(r,"Skill"..i,45,y,640,gap-5,function()
    if i==1 then passiveStars(id) else modal(a.name,Keywords.explain(a.text),nil,nil,true) end
   end)
   picture(b,"Skill_bar",0,0,640,gap-5,1)
   picture(b,"Skill_slot",18,(gap-73)/2,66,66,2)
   icon(b,if i==1 then a.id else UIKit.abilityKey(a.id),26,(gap-57)/2,50)
   label(b,a.name or "Passive",103,8,351,28,white,true,true)
   if i==1 then label(b,"All stars",466,10,145,22,gold)
   elseif a.cooldown then label(b,a.cooldown.." turns",466,10,145,22,gold) end
   local desc=label(b,Keywords.mark(a.text),103,39,505,gap-49,mist,true)
   desc.RichText=true
   Keywords.attach(desc)
   desc.Font=Enum.Font.BuilderSansMedium
   desc.TextWrapped=true
   local limit=Instance.new("UITextSizeConstraint")
   limit.MaxTextSize=if phone then 30 else 24 limit.Parent=desc
  end
  if not h then
   label(r,"Not owned",60,560,606,31,mist)
   if Backstory.has(id) then
    action(r,"Story","Story","Index",225,640,270,76,function() Backstory.open(id,0) end)
   end
   return
  end
  local function promote(key)
   if key=="starUp" then
    modal("Star up "..d.name.."?","Uses "..h.starCost.." of your "..h.dupes.." duplicate copies"..(if (Rules.starGoldCost(h) or 0)>0 then " and "..num(Rules.starGoldCost(h) or 0).." Gold." else "."),"Star up",function() change(key,id) end)
   else
    modal("Reset "..d.name.." to level 1?","You get back "..num(h.refundGold).." Gold and "..(h.refundCores or 0).." Rift Cores. Stars stay the same.","Reset",function() change(key,id) end)
   end
  end
  -- The same order as the hero card on the Units page (Gabr): upgrades first (Level up, Star up or Evolve,
  -- Buy copy), then where the hero stands in the party, then Reset and Story at the bottom.
  local row1,row2,row3=520,603,686
  levelButton(r,row1,id,41)
  if h.starCost then
   -- Star up costs copies and gold (Rules.starGoldCost); the button shows the gold and greys out when short.
   local starGold=Rules.starGoldCost(h) or 0
   local richEnough=state.gold>=starGold
   local ready=richEnough and h.dupes>=h.starCost
   if starGold==0 then
    action(r,"StarUp","Star up","StarUp",307,row1,204,75,if ready then function() promote("starUp") end else nil)
   else
    local b=action(r,"StarUp","","StarUp",307,row1,204,75,if ready then function() promote("starUp") end else nil,"Gold")
    local c=if ready then ink else white
    label(b,if richEnough then "Star up" else "Needs gold",76,6,120,28,c)
    icon(b,"Gold",74,35,30)
    label(b,num(starGold),106,36,92,28,c,true)
   end
  elseif Evolutions.ByHero[id] then
   action(r,"StarUp",Evolution.button(id,h.evo),"StarUp",307,row1,204,75,function() evolve(id) end)
  else
   action(r,"StarUp","Max stars","StarUp",307,row1,204,75,nil)
  end
  -- Buy copy, as on the Units page: Rift Cores for one more duplicate, until spare copies would turn into Cores.
  local price=Rules.copyCost(id)
  if price and h.dupes>=Rules.copiesKept(h,id) then price=nil end
  local enough=price~=nil and state.cores>=price
  local buy=action(r,"BuyCopy","","Cores",519,row1,168,75,if enough then function()
   modal("Buy a copy of "..d.name.."?","Costs "..num(price or 0).." Rift Cores. The copy counts like a summoned duplicate.","Buy copy",function() change("buyCopy",id) end)
  end else nil)
  local bc=if enough then white else mist
  label(buy,"Buy copy",57,7,100,27,bc)
  label(buy,if price then num(price) else "None",57,38,100,25,bc,true)
  local standing=rowOf(state.team,id)
  label(r,if standing=="Front" then "Front row" elseif standing=="Back" then "Back row" else "Not in your party",48,row2+22,300,32,mist,true)
  action(r,"EditParty","Edit party","EditTeam",369,row2,318,75,function() nav("units") end)
  action(r,"Reset","Reset","Reset",41,row3,318,70,if h.level>1 then function() promote("reset") end else nil)
  -- Backstory entries open at 1, 3 and 5 stars (Earl, 2026-12-17).
  action(r,"Story","Story","Index",369,row3,318,70,if Backstory.has(id) then function() Backstory.open(id,h.stars) end else nil)
 end
 local function chapters(mask,item,dismiss,art)
  local n=item.chapter
  local function turn(step)
   item.chapter=(n-1+step)%#Fields.scenes+1
   draw()
  end
  local p=surface(mask,"Chapters",(width-840)/2,(height-920)/2,840,920,"252E51","11172E",gold,26,2)
  p.Active=true
  closeX(p,840,dismiss)
  arrow(p,"PreviousChapter",26,22,false,function() turn(-1) end)
  arrow(p,"NextChapter",652,22,true,function() turn(1) end) -- left of the X
  label(p,"CHAPTER "..n.."  /  "..#Fields.scenes,110,24,540,23,gold)
  label(p,Story.place(n) or Fields.scenes[n].name,105,55,550,46,white,false,true)
  if art then
   local field=make("ImageLabel",p,"BattlefieldPreview",3,{
    Position=pos(36,118),Size=pos(768,352),ImageContent=art,ScaleType=Enum.ScaleType.Fit
   })
   curve(field,14)
   stroke(field,gold,2,.4)
  else
   label(p,"Preview unavailable",36,300,768,40,mist)
  end
  local saved=state.stageStars or {stages={},chests={}}
  local count=0
  for i,st in Campaign do
   if Fields.chapter(i)==n then
    local x,y=40+count%5*153,572+math.floor(count/5)*100
    local symbol=if i>state.stage then "Lock" elseif st.name:lower():find("boss") then "BossChallenge" else "Stage"
    action(p,"Stage"..i,st.name:match("^%d+%-%d+"),symbol,x,y,148,62,function() chooseStage(i) end,if i==stage then "Gold" else "Quiet")
    starRow(p,saved.stages[StageStars.key(i)] or 0,x+38,y+66,22)
    count+=1
   end
  end
  local chests=StageStars.CHESTS[n]
  if count==0 then
   label(p,"Battlefield preview",55,624,730,44,gold,false,true)
   label(p,"Stages for this chapter are coming soon.",55,692,730,30,mist)
  elseif chests then
   -- Chapter chests at 10, 20 and 30 stars, each opened once (server-checked).
   local total=StageStars.inChapter(saved.stages,n,#Campaign)
   local most=3*StageStars.PER_CHAPTER
   picture(p,"Star",40,490,44,44,4)
   label(p,total.." / "..most,90,496,108,34,white,true)
   local bar=fill(frame(p,"StarBar",205,507,300,20,3),ink,.1)
   curve(bar,10)
   stroke(bar,gold,1,.5)
   if total>0 then curve(fill(frame(bar,"Fill",0,0,300*math.min(1,total/most),20,4),gold),10) end
   for k,pay in chests do
    local need=StageStars.CHEST_STARS[k]
    local opened=saved.chests[StageStars.chestKey(n,k)]
    local ready=not opened and total>=need
    local contents=num(pay.gems).." Gems, "..num(pay.gold).." Gold and "..pay.cores.." Rift Cores"
    action(p,"Chest"..k,if opened then "Opened" else tostring(need),if opened then nil else "Rewards",525+(k-1)*100,486,92,66,function()
     if opened then modal("Chest opened","You already opened this chest. It held "..contents..".") return end
     if not ready then modal(need.."-star chest","Earn "..need.." stars in this chapter to open it. You have "..total..".\n\nInside: "..contents..".") return end
     local res=dispatch("claimChest",{chapter=n,chest=k})
     if res and res.ok then modal("Chest opened!","You got "..contents..".")
     else modal("Unable to open",res and res.message or "Try again in a moment.") end
    end,if ready then "Gold" else "Quiet")
   end
  end
  action(p,"Cancel","Close",nil,277,803,286,79,dismiss)
 end
 local function popup(art)
  local item=dialog
  local function dismiss() dialog=nil draw() end
  -- The mask only blocks the page behind: windows close with their X (Gabr: no tap-outside close). Question
  -- boxes don't darken the screen (Gabr). Chapters does, past the safe area to every edge, at any screen shape;
  -- the padding keeps the contents in place.
  local k=scale.Scale
  local sideways=math.max(0,(gui.AbsoluteSize.X/k-width)/2)+200
  local upright=math.max(0,(gui.AbsoluteSize.Y/k-height)/2)+200
  local mask=fill(hit(screen,"Dismiss",-sideways,-upright,width+sideways*2,height+upright*2,nil,30),ink,if item.chapter then .18 else 1)
  local pad=Instance.new("UIPadding")
  pad.PaddingTop,pad.PaddingBottom=UDim.new(0,upright),UDim.new(0,upright)
  pad.PaddingLeft,pad.PaddingRight=UDim.new(0,sideways),UDim.new(0,sideways)
  pad.Parent=mask
  mask.Active=true
  if item.chapter then chapters(mask,item,dismiss,art) return end
  local h=item[8] or if item[5] or item[6] or item[7] then 570 else 458
  -- On a phone the page is drawn very small, so a window there is drawn larger to keep its text readable.
  local zoom=math.clamp(.55/k,1,math.max(1,math.min(1.7,(width-40)/776,(height-60)/h)))
  local holder=frame(mask,"Window",width/2,height/2,776,h)
  holder.AnchorPoint=Vector2.new(.5,.5)
  local larger=Instance.new("UIScale")
  larger.Scale=zoom
  larger.Parent=holder
  local p=frame(holder,"Dialog",0,0,776,h)
  UIKit.panel(p)
  curve(p,20)
  UIKit.rule(p,104/h,.89)
  p.Active=true
  label(p,item[1],57,46,600,46,gold,false,true)
  closeX(p,776,dismiss)
  local body=label(p,item[2],60,110,656,if item[6] then 296 else 184)
  body.RichText=item[6]==true -- other texts can hold player names, which must not count as markup
  body.TextWrapped=true
  local limit=Instance.new("UITextSizeConstraint")
  limit.MaxTextSize=32 limit.Parent=body
  if item[7] then item[7](p) end
  if item[3] and not item[5] then
   action(p,"Cancel","Cancel",nil,80,h-120,286,79,dismiss)
   action(p,"Accept",item[3],nil,410,h-120,286,79,function() dialog=nil draw() item[4]() end,"Gold")
  elseif item[3] then
   action(p,"Accept",item[3],nil,245,h-120,286,79,function() dialog=nil draw() item[4]() end,"Gold")
  else
   action(p,"Cancel","Close",nil,245,h-120,286,79,dismiss)
  end
 end
 local function contents() -- everything on the hub canvas that belongs to the current page
  local list={}
  for _,o in screen:GetChildren() do
   local held=trip and trip.hold and (o.Name=="Left" or o:FindFirstChild("Left"))
   if o:GetAttribute("Page") and not keep[o] and not held then table.insert(list,o) end
  end
  table.sort(list,function(a,b) return a.Position.X.Offset<b.Position.X.Offset end)
  return list
 end
 -- Called while the old page is still up: lift it off the canvas and send it away.
 local function depart(kind,dir,before,here)
  local calm=Settings.reducedMotion()
  settle(false)
  trip={kind=kind,dir=dir,calm=calm,t=0,ghosts={},exits={},enters={},release={},
   length=Motion.Delay+Motion.Stagger*2+math.max(Motion.Enter,Motion.Flight)}
  if not before then return end
  -- Opening a hero on the Units page changes the right side only: the practice fight stays put.
  trip.hold=before.mode=="units" and here.mode=="units" and before.which==here.which and before.folio==here.folio
  local dx=if kind=="tab" and not calm then -dir*Motion.Slide*.45 else 0
  local dy=if (kind=="depth" or kind=="hero") and not calm then -dir*Motion.Rise*.5 else 0
  local bar=screen:FindFirstChild("PageBar",true)
  local function barred(at) return not ((at.mode=="summon" or at.mode=="banner") and not at.detail) and legacy[at.mode]==nil and (at.folio~=nil or at.mode~="units") end
  trip.swapBar=barred(before)~=barred(here)
  if bar and not trip.swapBar and bar.Parent==screen then
   trip.title=bar.Caption.Text
   local x,y=corner(bar)
   local old=bar.Caption
   leave(wrap(screen,old,x+old.Position.X.Offset,y+old.Position.Y.Offset,5),dx,dy)
  end
  local nav=screen:FindFirstChild(Motion.tab(before.mode))
  if nav and before.mode~=here.mode then
   trip.tab=rect(nav)
   trip.tabFace=nav:FindFirstChild("Selection")
  end
  if borrowed then
   -- Pages from HubUI (Tower, Events and so on) are live panels on loan, so a picture of them leaves instead.
   local ok,copy=pcall(function() return borrowed:Clone() end)
   if ok and copy then
    copy.Parent=screen
    local x,y=corner(restore.shown)
    copy.Position,copy.Size,copy.Visible=restore.shown.Position,restore.shown.Size,true
    leave(wrap(screen,copy,x,y,4),dx,dy)
   end
   unmount()
  end
  if kind=="step" then
   for _,o in contents() do
    local x,y=corner(o)
    local lane=if o.Name=="Motion" then o:FindFirstChildWhichIsA("GuiObject") else o
    if lane and slides(lane.Name) then
     leave(if lane~=o then {group=o} else wrap(screen,o,x,y,5),if calm then 0 else -dir*Motion.Slide*1.4,0)
    elseif lane and lane.Name~="PageBar" then
     if o.Name=="Motion" then x+=PAD y+=PAD end
     for _,part in lane:GetChildren() do
      if part:IsA("GuiObject") and slides(part.Name) then
       local px,py=corner(part)
       leave(wrap(screen,part,x+px,y+py,5),if calm then 0 else -dir*Motion.Slide*1.4,0)
      end
     end
     lane.Parent=screen
     lane.Position=pos(x,y)
     leave(wrap(screen,lane,x,y,4),0,0)
    end
   end
  else
   for _,o in contents() do
    if o.Name~="PageBar" or trip.swapBar then
     local x,y=corner(o)
     leave(if o.Name=="Motion" then {group=o,x=x,y=y} else wrap(screen,o,x,y,4),dx,dy)
    end
   end
  end
 end
 -- Called once the new page is built, and again if the page is rebuilt while still arriving.
 local function land()
  local kind,dir,calm=trip.kind,trip.dir,trip.calm
  trip.enters,trip.release={},{}
  local dx=if kind=="tab" and not calm then dir*Motion.Slide else 0
  local dy=if kind~="tab" and not calm then dir*Motion.Rise else 0
  local bar=screen:FindFirstChild("PageBar")
  if bar and trip.title and trip.title~=bar.Caption.Text then
   local caption=bar.Caption
   local x=caption.Position.X.Offset
   local y=caption.Position.Y.Offset
   local edge=caption.TextStrokeTransparency
   table.insert(trip.enters,function(t)
    local p=(t-Motion.Delay)/Motion.Enter
    local e=ease(p/.6,Enum.EasingStyle.Quad)
    caption.TextTransparency=1-e
    caption.TextStrokeTransparency=1-(1-edge)*e
    caption.Position=pos(x+dx*.5*(1-ease(p)),y)
   end)
  end
  if trip.tab then
   local face
   for _,o in screen:GetChildren() do
    local mark=o:FindFirstChild("Selection")
    if mark and o:FindFirstChild("Diamond") then face=mark end
   end
   if face then
    local now=rect(face.Parent)
    local gx,gy=trip.tab.x-now.x,trip.tab.y-now.y
    local near=not calm and math.abs(if portrait then gy else gx)<12 -- same rail
    local rest={}
    for _,o in face.Parent:GetChildren() do
     if o==face or o.Name=="Diamond" then rest[o]=o.Position end
    end
    local alpha=face.BackgroundTransparency
    local edge=face:FindFirstChildWhichIsA("UIStroke")
    table.insert(trip.enters,function(t)
     local e=ease(t/Motion.Glide)
     for o,at in rest do
      if near then o.Position=at+pos(gx*(1-e),gy*(1-e))
      elseif o~=face then o.BackgroundTransparency=1-e end
     end
     if not near then
      face.BackgroundTransparency=1-(1-alpha)*e
      if edge then edge.Transparency=1-e end
     end
    end)
   end
  end
  local lanes={}
  for _,o in contents() do
   if o.Name~="PageBar" or trip.swapBar then table.insert(lanes,o) end
  end
  if kind=="step" then
   -- The panel is already in place under the old one, so the two dissolve without a dark gap.
   for _,lane in lanes do
    local lx,ly=corner(lane)
    for _,part in lane:GetChildren() do
     if part:IsA("GuiObject") and slides(part.Name) then
      local px,py=corner(part)
      arrive(wrap(screen,part,lx+px,ly+py,4),0,if calm then 0 else dir*Motion.Slide*1.4,0)
     end
    end
   end
   return
  end
  for i,lane in lanes do
   local lx,ly=corner(lane)
   local card=kind=="hero" and not calm and trip.origin and lane:FindFirstChild("Portrait")
   if card then
    -- The card grows out of the tile that was tapped. No group here, so it stays sharp while scaling.
    local w,h=card.Size.X.Offset,card.Size.Y.Offset
    local home,at=card.Position,trip.origin
    local x,y=lx+home.X.Offset+w/2,ly+home.Y.Offset+h/2
    local grow=Instance.new("UIScale")
    grow.Parent=card
    card.AnchorPoint=Vector2.new(.5,.5)
    card.ZIndex=6
    card.Parent=screen
    card:SetAttribute("Page",true)
    table.insert(trip.enters,function(t)
     local e=ease(t/Motion.Flight)
     local s=math.clamp(at.w/w,.2,1)
     grow.Scale=s+(1-s)*e
     card.Position=pos(at.x+at.w/2+(x-at.x-at.w/2)*e,at.y+at.h/2+(y-at.y-at.h/2)*e)
    end)
    table.insert(trip.release,function()
     if card.Parent~=screen then return end
     grow:Destroy()
     card.AnchorPoint=Vector2.zero
     card.ZIndex=2
     card.Position=home
     card:SetAttribute("Page",nil)
     card.Parent=lane
    end)
   end
   arrive(wrap(screen,lane,lx,ly),Motion.Delay+(i-1)*Motion.Stagger,dx,dy)
  end
 end
 local function popOut()
  local mask=screen:FindFirstChild("Dismiss")
  if not mask then return end
  local g=make("CanvasGroup",screen,"Leaving",30,{Position=mask.Position,Size=mask.Size,Interactable=false})
  mask.Position=UDim2.new()
  mask.Parent=g
  keep[g]=true
  local tween=TweenService:Create(g,TweenInfo.new(Motion.Exit,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{GroupTransparency=1})
  tween.Completed:Connect(function() drop(g) end)
  tween:Play()
 end
 local function popIn()
  local mask=screen:FindFirstChild("Dismiss")
  local p=mask and (mask:FindFirstChild("Dialog",true) or mask:FindFirstChild("Chapters"))
  if not p then return end
  local info=TweenInfo.new(Motion.Pop,Enum.EasingStyle.Quint,Enum.EasingDirection.Out)
  local shade=mask.BackgroundTransparency
  mask.BackgroundTransparency=1
  TweenService:Create(mask,info,{BackgroundTransparency=shade}):Play()
  if Settings.reducedMotion() then return end
  local grow=Instance.new("UIScale")
  grow.Scale=.94
  grow.Parent=p
  p.AnchorPoint=Vector2.new(.5,.5)
  p.Position+=pos(p.Size.X.Offset/2,p.Size.Y.Offset/2)
  TweenService:Create(grow,info,{Scale=1}):Play()
 end
 local function paint()
  local here={mode=mode,detail=detail,folio=folio,which=which,stage=if mode=="campaign" then stage else nil}
  -- The practice fight is drawn beside the page, so it can't fade out with it: take it down first.
  if shown and shown.mode=="units" and (mode~="units" or folio) then builder.stop() end
  if not still then
   local kind,dir
   -- Into or out of the fight's frame: the battle is the page, so nothing slides.
   if mode=="battle" or (shown and shown.mode=="battle") then kind,dir=nil,0
   elseif shown then kind,dir=Motion.route(shown,here,heading) else kind,dir="open",1 end
   if seen and dialog~=seen then
    if not dialog then popOut() end
    seen=nil
   end
   if kind then
    local from=if kind=="hero" and Motion.pressed and Motion.pressed:IsDescendantOf(screen) then rect(Motion.pressed) else nil
    depart(kind,dir,shown,here)
    trip.origin=from
    if trip.tabFace then
     local f=trip.tabFace
     local r=rect(f)
     local nextTab=screen:FindFirstChild(Motion.tab(mode))
     local n=nextTab and rect(nextTab)
     -- Same rail: the marker travels. Other rail: it fades here and appears there.
     if not n or trip.calm or math.abs(if portrait then n.y-trip.tab.y else n.x-trip.tab.x)>=12 then
      leave(wrap(screen,f,r.x,r.y,6),0,0)
     end
     trip.tabFace=nil
    end
   end
  end
  unmount()
  for _,o in screen:GetChildren() do
   if not keep[o] then o:Destroy() end
  end
  scale=Instance.new("UIScale")
  scale.Parent=screen
  layout()
  bg.Visible=mode~="battle" -- in a fight only the frame is drawn, over the battlefield
  local valley=not detail and (mode=="campaign" or mode=="events")
  local chapter=if mode=="campaign" and not detail then (dialog and dialog.chapter) or Fields.chapter(stage) else nil
  local content
  if chapter then
   fieldUp=true
   content=Fields.preview(chapter)
  elseif not fieldUp then Fields.preview()
  elseif still then fieldUp=false Fields.preview()
  else
   -- The chapter picture is shared with the battle. Hand it back once it has faded, not before.
   fieldUp=false
   task.delay(Motion.Backdrop+.05,function() if not fieldUp then Fields.preview() end end)
  end
  local key=if chapter and content then "CampaignField" elseif valley then "Landscape" else "Astral"
  if bg:GetAttribute("Key")~=key then
   local old=bg:GetChildren()
   local z=(bg:GetAttribute("Layer") or 0)+2
   bg:SetAttribute("Key",key)
   bg:SetAttribute("Layer",z)
   local pic=if key=="CampaignField" then make("ImageLabel",bg,key,1,{ImageContent=content})
    else (if valley then rewards.picture else picture)(bg,key,0,0,0,0,1)
   pic.Size=UDim2.new(1,-1000,1,-880)
   pic.Position=pos(500,430)
   pic.ScaleType=Enum.ScaleType.Crop
   pic.ZIndex=z
   local shade=if valley then .73 else .82
   local scrim=fill(frame(bg,"Scrim",0,0,1,1,z+1),ink,shade)
   scrim.Size=UDim2.fromScale(1,1)
   if still or #old==0 or not shown then
    for _,o in old do o:Destroy() end
   else
    local info=TweenInfo.new(Motion.Backdrop,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut)
    pic.ImageTransparency=1
    scrim.BackgroundTransparency=1
    TweenService:Create(pic,info,{ImageTransparency=0}):Play()
    TweenService:Create(scrim,info,{BackgroundTransparency=shade}):Play()
    task.delay(Motion.Backdrop+.03,function() for _,o in old do o:Destroy() end end)
   end
  end
  tickFeatured=nil
  if (mode~="summon" and mode~="banner") or detail or legacy[mode] then menu() end
  local chrome={}
  for _,o in screen:GetChildren() do chrome[o]=true end
  local start_=if portrait then 10 else 240
  local l=frame(screen,"Left",start_,253,860,784)
  local r=frame(screen,"Right",if portrait then 70 else 1100,if portrait then 1005 else 253,739,784)
  if legacy[mode] then
   borrowed=legacy[mode]
   UIKit.panel(borrowed)
   restore={parent=borrowed.Parent,position=borrowed.Position,size=borrowed.Size}
   borrowed.Position=pos(if portrait then 4 else 240,165)
   borrowed.Size=pos(if portrait then 872 else 1600,if portrait then 1500 else 862)
   borrowed.Parent=screen
   UIKit.growCaps(borrowed,if phone then scale.Scale else 1)
   restore.shown={Position=borrowed.Position,Size=borrowed.Size,AnchorPoint=borrowed.AnchorPoint}
  elseif mode=="modes" then modes()
  elseif folio then
   local h=if portrait then 1410 else 797
   picture(screen,"Folio",(width-h*.6)/2,249,h*.6,h,3)
  elseif mode=="units" then team(l,r)
  elseif detail then hero(l,r)
  elseif mode=="summon" then summon()
  elseif mode=="banner" then winterBanner()
  elseif mode=="campaign" then campaign(l,r)
  elseif mode~="battle" then error("no Events panel to borrow") end -- in a fight only the frame is drawn -- the old Event preview page is gone: the standard panels take over
  -- Your team in the chapter scene, under the left panel of the campaign page only.
  if mode=="campaign" and not detail and not folio and not legacy[mode] then
   scene.show(screen,{team=state.team,owned=owned,heroes=Heroes,ground=content,card=art,x=start_,y=253+95,z=1,
    tap=function(b,id,list) Motion.pressed=b; selectHero(id,list) end,
    free=state.slots-#rowList(state.team),add=function() nav("units") end})
   local root=scene.root()
   if root then keep[root]=true end
  else
   scene.hide(mode=="summon" or mode=="banner")
  end
  for _,o in screen:GetChildren() do
   if o:IsA("GuiObject") and not keep[o] then
    if o.Name=="PageBar" then o:SetAttribute("Page",true)
    elseif not chrome[o] then
     if (o==l or o==r) and #o:GetChildren()==0 then o:Destroy() else o:SetAttribute("Page",true) end
    end
   end
  end
  if dialog then popup(content) end
  if not still then
   if trip then land() advance() start() end
   if dialog and dialog~=seen then popIn() seen=dialog end
  end
  shown=here
  heading=1
 end
 function draw()
  -- No page while the hub is closed (render(false) cleared mode). A popup or card asked for after a server reply
  -- can arrive then; painting it would draw a page that doesn't exist and turn hub motion off for the session.
  if failed or not mode then return end
  local ok,err=pcall(paint)
  if not ok and not still then
   -- Motion is a finish, never a dependency: drop it and draw the same page without it.
   warn("Hub motion is off",err)
   still=true
   settle(false)
   for o in keep do o:Destroy() end
   table.clear(keep)
   ok,err=pcall(paint)
  end
  if not ok then
   unmount()
   failed=true
   gui.Enabled=false
   battleGui:SetAttribute("HubChrome",false)
   Fields.preview()
   warn("Using standard hub panels on this page",mode,err)
   task.defer(dispatch,"fallback")
  end
 end
 -- A menu window opened or closed: the gold marker slides to its button and back, as it does between pages.
 local function marked() -- the lit menu button
  for _,o in screen:GetChildren() do
   if o:FindFirstChild("Selection") and o:FindFirstChild("Diamond") then return o end
  end
  return nil
 end
 local function cover(key,open)
  local target=if open then key elseif overlay==key then nil else overlay
  if target==overlay then return end
  overlay=target
  battleGui:SetAttribute("Window",overlay~=nil) -- the Spotlight stays under open windows
  if not gui.Enabled or not mode then return end
  settle(true)
  local old=marked()
  local from=old and rect(old)
  draw()
  local tab=marked()
  if still or not from or not tab or Settings.reducedMotion() then return end
  local to=rect(tab)
  local info=TweenInfo.new(Motion.Glide,Enum.EasingStyle.Quint,Enum.EasingDirection.Out)
  local near=math.abs(from.x-to.x)<12
  for _,o in tab:GetChildren() do
   if o.Name=="Selection" or o.Name=="Diamond" then
    local goal={}
    if near then
     goal.Position=o.Position
     o.Position+=pos(0,from.y-to.y)
    else -- the other side of the screen: it fades in there
     goal.BackgroundTransparency=o.BackgroundTransparency
     o.BackgroundTransparency=1
    end
    TweenService:Create(o,info,goal):Play()
   end
  end
 end
 local function watch(guiName,windowName,key)
  task.spawn(function()
   local window=player.PlayerGui:WaitForChild(guiName)
   local prop="Enabled"
   if windowName then
    prop="Visible"
    while not window:FindFirstChild(windowName,true) do window.DescendantAdded:Wait() end
    window=window:FindFirstChild(windowName,true)
   end
   window:GetPropertyChangedSignal(prop):Connect(function()
    cover(if key=="shop" then shopKey elseif key=="claim" and window:GetAttribute("Challenge") then "modes" else key,window[prop])
   end)
  end)
 end
 watch("RiftfallShop","ShopWindow","shop")
 watch("NewsGui","News","news")
 watch("CodexGui","Codex","codex")
 watch("RewardsGui",nil,"claim")
 local function render(active,data,page,team,selected,last,playing)
  if not active or not data then
   tickFeatured=nil
   if mode=="campaign" or fieldUp==false then Fields.preview() end
   fieldUp=false
   settle(true)
   if gui.Enabled then dip() end
   unmount()
   gui.Enabled=false
   mode=nil
   shown=nil
   seen=nil
   local demo=gui:FindFirstChild("PyreShowcase")
   if demo then demo:Destroy() end
   scene.hide()
   battleGui:SetAttribute("HubChrome",false)
   return
  end
  local pageKey=if page=="index" then "units" else page
  local reset=mode~=pageKey or which~=team
  state,mode,which,stage,result,battle=data,pageKey,team,selected,last,playing
  owned={}
  for _,h in data.heroes do owned[h.id]=h end
  if reset then
   showLast=false
   detail=nil folio=nil dirty=false dialog=nil filters=UnitFilter.fresh(filters and filters.sort) all=page=="index" scroll=0
   failed=false -- a page that broke falls back only until the player opens another page
  end
  if not dirty then draft=clone(data[team] or data.team)
  else
   -- An unsaved party can still hold a hero the fresh data no longer has (the dev panel removed it or reset the
   -- save): the Units page reads each party hero's stats and would break.
   for _,row in {"Front","Back"} do
    for i=#draft[row],1,-1 do
     if not owned[draft[row][i]] then table.remove(draft[row],i) end
    end
   end
  end
  -- Same for an open unit card: the Units page's card needs the hero's own levels and stars.
  if detail and pageKey=="units" and not owned[detail] then detail=nil end
  if not gui.Enabled and not failed and pageKey~="battle" then dip() end
  draw()
  gui.Enabled=not failed
  battleGui:SetAttribute("HubChrome",gui.Enabled and pageKey=="battle") -- BattleUI and HubUI hide their old buttons
 end
 -- The end of the loading screen: once, every piece of the hub comes in from the edge it lives on.
 local function entrance()
  if still or dialog or not gui.Enabled then return end
  local ok,err=pcall(function()
   settle(true)
   trip={kind="open",dir=1,calm=Settings.reducedMotion(),t=0,ghosts={},exits={},enters={},release={},length=.95}
   if trip.calm then trip=nil return end
   local pages=contents()
   for i,o in pages do
    local x,y=corner(o)
    arrive(wrap(screen,o,x,y),.28+(i-1)*.06,if x+o.Size.X.Offset/2<width/2 then -60 else 60,40)
   end
   local k=screen.AbsoluteSize.X/math.max(1,width)
   local sideways=math.max(0,(gui.AbsoluteSize.X/k-width)/2)+20
   local upright=math.max(0,(gui.AbsoluteSize.Y/k-height)/2)+100
   for _,o in screen:GetChildren() do
    if o:IsA("GuiObject") and not o:GetAttribute("Page") and not keep[o] then
     local x,y=corner(o)
     local w,h=o.Size.X.Offset,o.Size.Y.Offset
     local home,dx,dy,delay=o.Position,0,0,.1
     local gaps={x+w/2,width-x-w/2,y+h/2,height-y-h/2} -- to the left, right, top and bottom edge
     local near=math.min(table.unpack(gaps))
     if near==gaps[3] then dy=-(y+h+upright)
     elseif near==gaps[4] then dy=height-y+upright delay=.36
     elseif near==gaps[1] then dx=-(x+w+sideways) delay=.16
     else dx=width-x+sideways delay=.16 end
     local function at(t)
      local e=1-(1-math.clamp((t-delay)/.42,0,1))^3
      o.Position=home+pos(dx*(1-e),dy*(1-e))
     end
     table.insert(trip.enters,at)
     table.insert(trip.release,function() o.Position=home end)
    end
   end
   advance()
   start()
  end)
  if not ok then
   warn("The hub opens without its entrance",err)
   trip=nil
   draw()
  end
 end
 -- Opens a hero's card (the defeat screen's Level up button), after render has opened the Units page.
 local function focus(id)
  if not (owned and owned[id]) then return end
  local list={}
  for _,row in {"Front","Back"} do
   for _,h in (draft and draft[row]) or {} do table.insert(list,h) end
  end
  if not table.find(list,id) then list={id} end
  fromList=list folio=nil detail=id draw()
 end
 return {tickFeatured=function() if tickFeatured then tickFeatured() end end,render=render,entrance=entrance,focus=focus,hide=function() settle(true) unmount() scene.hide() gui.Enabled=false Fields.preview() battleGui:SetAttribute("HubChrome",false) end}
end
return View

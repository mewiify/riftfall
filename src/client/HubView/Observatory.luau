-- The Observatory • rotating Rift banner. Ownership and purchases stay with HubView.
local Gate = require(script.Parent.Parent.SummonResults.GateArt)
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local hex = Color3.fromHex
local pos = UDim2.fromOffset
local gold, ivory, mist = hex("FFDE93"), hex("FFF8E9"), hex("CEDDF4")
local night, rim = hex("10162F"), hex("DDBB77")

-- Borrow the same sheets as the reveal. Retain once per mount and release on page teardown.
local function orbits(root, x, y, diameter, still)
 local sheets = {}
 local function layer(sheet, key, factor, opacity, speed)
  if sheets[sheet] == nil then
   local ok, release = pcall(Gate.retain, sheet)
   sheets[sheet] = ok
   if ok then root.Destroying:Once(release) end
  end
  if not sheets[sheet] then return end
  local image = Gate.image(key)
  local d = math.floor(diameter * factor)
  image.Size, image.Position = pos(d,d), pos(x,y)
  image.ImageTransparency = 1 - opacity
  image.ZIndex = 1
  image.Parent = root
  if speed and not still and not GuiService.ReducedMotionEnabled then
   local spin = TweenService:Create(image,TweenInfo.new(speed,Enum.EasingStyle.Linear,Enum.EasingDirection.InOut,-1),{Rotation=360})
   image.Destroying:Once(function() spin:Cancel() end)
   spin:Play()
  end
 end
 layer("GateOuter","Outer",1.95,.32)
 layer("GateSeal","Seal",1.65,.17)
 layer("GateOuter","Outer",1,.98)
 layer("GateSeal","Seal",.86,.52)
 layer("GateInner","Inner",.95,.91,78)
end

return function(ui, context)
 local frame,fill,label,icon,hit = ui.frame,ui.fill,ui.label,ui.icon,ui.hit
 local small = context.portrait
 local w,h = context.width,context.height
 local cx = w/2
 local root = frame(context.screen,"Observatory",0,0,w,h,2)
 root.ClipsDescendants = true
 local function disk(parent,name,x,y,size,color,edge,z)
  local f = fill(frame(parent,name,x-size/2,y-size/2,size,size,z),color)
  ui.curve(f,size/2)
  ui.stroke(f,edge,2)
  return f
 end
 local function text(parent,value,x,y,width,height,color,serif)
  local t = label(parent,value,x,y,width,height,color,false,serif)
  t.TextStrokeColor3 = hex("070B1D")
  t.TextStrokeTransparency = if serif then .33 else .55
  return t
 end
 local function pill(name,caption,x,y,width,height,callback)
  local button = hit(root,name,x,y,width,height,callback)
  fill(button,night,.1)
  ui.curve(button,height/2)
  local edge = ui.stroke(button,rim,1.6,.19)
  edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
  text(button,caption,12,(height-31)/2,width-24,31,ivory)
  return button
 end
 local function history()
  local pulls = context.pulls
  local ids = {}
  for i,pull in pulls do ids[i]=pull.id end
  text(root,"Last summon",cx-355,small and 198 or 96,710,66,gold,true)
  local single = #pulls==1
  local cols = if single then 1 elseif small then 3 else 5
  local cardW = if single then 328 elseif small then 172 else 184
  local cardH = cardW*2
  local step = cardW+32
  local rows = math.ceil(#pulls/cols)
  local gap = if small then 22 else 34
  local top = (h-rows*(cardH+gap)+gap)/2+22
  for i,pull in pulls do
   local row = math.floor((i-1)/cols)
   local count = math.min(cols,#pulls-row*cols)
   local x = cx+(i-1-row*cols-(count-1)/2)*step-cardW/2
   local y = top+row*(cardH+gap)
   local d = ui.heroes[pull.id]
   local b = hit(root,"Result"..i,x,y,cardW,cardH,function() context.inspect(pull.id,ids) end)
   ui.art(b,pull.id,cardW,cardH)
   text(b,d.name,7,cardH*.71,cardW-14,cardH*.09,ivory)
   text(b,d.rarity,7,cardH*.82,cardW-14,cardH*.07,ui.colors[d.rarity])
   if pull.new then ui.picture(b,"New_tag",(cardW-91)/2,-6,91,34,6) end
  end
 end

 local top = if small then 42 else 116
 local left = if small then 28 else 64
 pill("Back",if context.history then "‹  Rift Summon" elseif context.battle then "‹  Back to battle" else "‹  Back",left,top,small and 263 or 285,78,context.back)
 ui.chip(root,"Gems",ui.num(context.state.gems),w-left-229,top+9,229)
 if context.history then
  history()
  return nil
 end

 local cy = if small then 487 else 523
 local size = if small then 542 else 676
 orbits(root,cx,cy,size,context.still)
 local topText = if small then 161 else 83
 text(root,"F E A T U R E D   H E R O E S",cx-315,topText,630,28,gold)
 local countdown = text(root,"",cx-305,topText+46,610,34,ivory)
 local coreSize = if small then 302 else 362
 local core = disk(root,"Star compass",cx,cy,coreSize,night,rim,3)
 local symbol = coreSize*.48
 icon(core,"Summon",(coreSize-symbol)/2,coreSize*.13,symbol)
 text(core,"Rift Summon",14,coreSize*.64,coreSize-28,coreSize*.12,gold,true)
 local oddsW = if small then 352 else 336
 pill("HeroOdds","Summon odds   ›",cx-oddsW/2,if small then 689 else 748,oddsW,76,context.odds)

 local ids = context.ids
 local d = if small then 338 else 461
 local heroY = if small then 984 else 454
 for i,id in ids do
  local def = ui.heroes[id]
  local center = if i==1 then (if small then 229 else 393) else (if small then 651 else 1687)
  local edge = ui.colors[def.rarity]
  local b = hit(root,"Inspect"..id,center-d/2,heroY-d/2,d,d+190,function() context.inspect(id,ids) end)
  disk(b,"Rim",d/2,d/2,d+16,night,rim,1)
  local portrait = disk(b,"Portrait",d/2,d/2,d,night,gold,2)
  if ui.hasPicture("Card"..id) then
   local p = ui.picture(portrait,"Card"..id,0,0,d,d,1)
   -- Frame a square inside the existing upper-body card, excluding its border and footer.
   p.ImageRectOffset,p.ImageRectSize = Vector2.new(10,98),Vector2.new(236,236)
   ui.curve(p,d/2)
  else
   ui.sketch(portrait,def.rarity,{x=d*.15,y=d*.12,w=d*.7,h=d*.72,z=1,tag=false})
  end
  if ui.isNew(id,context.now) then ui.newTag(b,d*.74,16,96,38,8) end
  local badge = fill(frame(b,"Rarity",d/2-132,d-29,264,54,4),night)
  ui.curve(badge,27)
  ui.stroke(badge,rim,2)
  text(badge,string.upper(def.rarity),10,12,244,28,edge)
  text(b,def.name,-10,d+40,d+20,if small then 52 else 67,ivory,true)
  local chance = context.chances[id]
  local rate = if chance then string.format("%.3f",chance):gsub("0+$",""):gsub("%.$","").."%" else "—"
  text(b,rate.." per summon",0,d+(if small then 111 else 124),d,31,mist)
 end

 local meterY = if small then 1392 else 896
 local meterW = if small then 694 else 372
 for i,tier in {"Epic","Legendary","Mythic"} do
  local x = if small then cx-meterW/2 else cx+(i-2)*422-meterW/2
  local y = if small then meterY+(i-1)*94 else meterY
  local group = frame(root,"Guarantee"..tier,x,y,meterW,74,4)
  local maximum = ui.config.Pity[tier]
  local amount = context.state.pity[tier] or 0
  local color = ui.colors[tier]
  icon(group,tier,0,9,51)
  local heading = if tier=="Mythic" then tier else tier.."+"
  label(group,heading,61,3,meterW-197,32,color,true)
  local counter = label(group,amount.." / "..maximum,meterW-133,3,133,31,ivory)
  counter.TextXAlignment = Enum.TextXAlignment.Right
  local track = fill(frame(group,"Track",62,48,meterW-64,11),hex("414765"))
  ui.curve(track,6)
  local length = math.floor((meterW-64)*math.clamp(amount/maximum,0,1))
  if length>0 then ui.curve(fill(frame(track,"Progress",0,0,length,11),color),6) end
 end
 local buttonY = if small then 1761 else 1036
 local buttonW = if small then 393 else 449
 local buttonH = if small then 135 else 114
 for i,count in {1,10} do
  local cost = if count==1 then ui.config.SummonCost else ui.config.SummonTenCost
  local x = if i==1 then cx-buttonW-14 else cx+14
  local b = ui.action(root,"Pull"..count,"",nil,x,buttonY,buttonW,buttonH,function()
   context.purchase(count,cost)
  end,if i==1 then "Quiet" else "Gold")
  local color = if i==1 then ivory else night
  local mid = buttonH/2
  label(b,"Summon "..count,24,mid-21,buttonW-205,42,color)
  icon(b,"Gems",buttonW-170,mid-25,50)
  label(b,ui.num(cost),buttonW-119,mid-19,98,38,color)
 end
 if not context.state.firstTenDone then
  text(root,"First 10: "..ui.config.FirstTenGuarantee.." or better",cx-370,buttonY-58,740,33,gold)
 end
 if #context.pulls>0 then
  pill("LastSummon","Last summon",if small then cx-172 else 89,if small then 1934 else 1053,344,78,context.last)
 end
 return countdown
end

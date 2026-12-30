-- Shared shortlist renderer. Load textures when visible and release after the last owner leaves.
local index = require(script:WaitForChild("Index"))
local run = game:GetService("RunService")
local tween = game:GetService("TweenService")
local debris = game:GetService("Debris")
local enc = game:GetService("EncodingService")
local book = {heroes={}, enemies={}, skills={}}
local SIZE = 768
local clipBook = {}
local pixelSpecs = {}
-- Icons and faces need only a small corner of a unit's 768 px sheet. Crop them into their own small
-- images so a summon, a hero list or a story portrait never holds whole sheets in image memory.
local cropRegion = require(script.Parent:WaitForChild("CardRegions"))(function(id)
	local spec = pixelSpecs[id]
	local blocks = {}
	local folder = script:WaitForChild(spec.dir)
	for i=1,spec.chunks do blocks[i] = require(folder:WaitForChild("Pixels"..i)) end
	local data = enc:DecompressBuffer(enc:Base64Decode(buffer.fromstring(table.concat(blocks))),Enum.CompressionAlgorithm.Zstd)
	assert(buffer.len(data)==SIZE*SIZE*4,"Corrupt "..id.." texture")
	return data, SIZE
end,"Unit icon")
local ImageMemory = require(script.Parent:WaitForChild("ImageMemory"))

local function unpackData(folder,key,n)
	local blocks = {}
	for i=1,n do blocks[i] = require(folder:WaitForChild(key..i)) end
	return enc:DecompressBuffer(enc:Base64Decode(buffer.fromstring(table.concat(blocks))),Enum.CompressionAlgorithm.Zstd)
end

local function unit(id,spec)
	local art={ready=true,shortlist=true,attackCue=10/24,passiveIndex=math.max(1,#spec.keys),iconKeys={}}
	local sheet,clips
	local count = 0
	local function load()
		local folder=script:WaitForChild(spec.dir)
		clips=clips or clipBook[id]
		if not clips then
			clips=game:GetService("HttpService"):JSONDecode(buffer.tostring(unpackData(folder,"Clips",1)))
			clipBook[id]=clips
		end
		if not sheet then
			local data=unpackData(folder,"Pixels",spec.chunks)
			assert(buffer.len(data)==768*768*4,"Corrupt "..id.." texture")
			local size=Vector2.new(768,768)
			local image=assert(ImageMemory.create(size,"Unit sheet "..id),"Image memory unavailable")
			image:WritePixelsBuffer(Vector2.zero,size,data)
			sheet=image
		end
	end
	local function own(holder)
		if not sheet then
			local ok,reason=pcall(load)
			if not ok then warn("Unable to draw "..id,reason) return false end
		end
		count+=1
		holder.Destroying:Once(function()
			count-=1
			if count==0 then
				task.delay(1.5,function()
					if count==0 and sheet then ImageMemory.free(sheet) sheet=nil end
				end)
			end
		end)
		return true
	end
	local function region(view,k)
		local a=clips.regions[k]
		view.ImageRectOffset=Vector2.new(a[1],a[2])
		view.ImageRectSize=Vector2.new(a[3],a[4])
		view.Name=k
	end
	local function image(parent,k)
		local v=Instance.new("ImageLabel")
		v.BackgroundTransparency=1
		v.AnchorPoint=Vector2.new(.5,.5)
		v.ImageContent=Content.fromObject(sheet)
		region(v,k)
		v.Parent=parent
		return v
	end
	for j,k in spec.keys do
		local idx=if j==1 then art.passiveIndex else j-1
		table.insert(art.iconKeys,idx)
		if spec.hero then book.skills[k]={art,idx} end
	end
	pixelSpecs[id]=spec
	function art.icon(parent,idx,scale)
		local v=Instance.new("ImageLabel")
		v.AnchorPoint=Vector2.new(.5,.5)
		v.BackgroundTransparency=1
		v.Position=UDim2.fromScale(.5,.5)
		v.Size=UDim2.fromScale(scale or 1,scale or 1)
		v.ScaleType=Enum.ScaleType.Fit
		local key=if not idx or idx==0 then "Face" else "skill"..(spec.keys[idx+1] or spec.keys[1] or "Attack")
		local ok,reason=pcall(function()
			if not clips then
				clips=clipBook[id] or game:GetService("HttpService"):JSONDecode(buffer.tostring(unpackData(script:WaitForChild(spec.dir),"Clips",1)))
				clipBook[id]=clips
			end
			local a=assert(clips.regions[key],"No "..key.." region")
			local content,release=cropRegion(id,id.."/"..key,{id,a[1],a[2],a[3],a[4]})
			v.ImageContent=content
			v.Destroying:Once(release)
		end)
		if not ok then warn("Unable to draw "..id,reason) end
		v.Name=key
		v.Parent=parent
		return v
	end
	function art.actor(parent,scale,static)
		local stage=Instance.new("Frame")
		stage.Name=spec.id
		stage.BackgroundTransparency=1
		stage.AnchorPoint=Vector2.new(.5,.5)
		stage.Position=UDim2.fromScale(.5,.5)
		stage.Size=UDim2.fromScale(scale or 1,scale or 1)
		Instance.new("UIAspectRatioConstraint",stage).AspectRatio=1
		if not own(stage) then stage:Destroy() return nil end
		stage.Parent=parent
		local nodes,actor={},{}
		local move,clock,rate,last="Idle",0,1,-1
		local function draw(i)
			if last==i then return end
			last=i
			local f=clips.frames[move][i+1]
			for n,p in f do
				local v=nodes[n]
				if not v then
					v=image(stage,p[1])
					v.ZIndex=n+1
					v.ScaleType=Enum.ScaleType.Stretch
					nodes[n]=v
				elseif v.Name~=p[1] then region(v,p[1]) end
				v.Visible=true
				v.Position=UDim2.fromScale(.5+(p[2]-180)/402,.905+(p[3]-335)/402)
				v.Size=UDim2.fromScale(p[4]/402,p[5]/402)
				v.Rotation=p[6]
				v.ImageTransparency=1-p[7]
			end
			for n=#f+1,#nodes do nodes[n].Visible=false end
		end
		function actor.play(name,speed)
			local key=string.gsub(name or "Idle","%s+","")
			if key=="Ability" then key=spec.keys[2] or spec.keys[1] or "Heavy" end
			move=if clips.frames[key] then key else "Attack"
			clock,rate,last=0,speed or 1,-1
			draw(0)
		end
		draw(0)
		if static then return actor end
		local conn=run.PreRender:Connect(function(dt)
			if not stage.Parent or not parent.Visible or (parent.Parent and parent.Parent:IsA("GuiObject") and not parent.Parent.Visible) then return end
			local len=#clips.frames[move]
			clock+=math.min(dt,.1)*rate*24
			local cue=clips.cues[move]
			if last<cue and clock>=cue then draw(cue) return end
			if clock>=len then
				if move=="Idle" then clock%=len else actor.play("Idle",1) return end
			end
			draw(math.floor(clock))
		end)
		stage.Destroying:Once(function() conn:Disconnect() end)
		return actor
	end
	function art.impact(move)
		return math.max(0,spec.cues[move] or 10)/24
	end
	function art.cast(field,src,target,move,speed)
		local rate=speed or 1
		local cue=art.impact(move)/rate
		if not src.Parent or not target.Parent or not field.Parent then return cue end
		local root=Instance.new("Frame")
		if not own(root) then root:Destroy() return cue end
		root.Name=id.."Effect"
		root.Size=UDim2.fromScale(1,1)
		root.BackgroundTransparency=1
		root.ZIndex=35
		root.Parent=field
		debris:AddItem(root,cue+.46/rate)
		local size=field.AbsoluteSize
		local function xy(v)
			local pt=v.AbsolutePosition+v.AbsoluteSize*.5-field.AbsolutePosition
			return UDim2.fromScale(pt.X/math.max(size.X,1),pt.Y/math.max(size.Y,1))
		end
		local start,finish=xy(src),xy(target)
		local radius=math.clamp(target.AbsoluteSize.Y*.84,32,152)
		if src~=target then
			local shot=image(root,"Ember")
			shot.ZIndex=36
			shot.Position=start
			shot.Size=UDim2.fromOffset(radius*.55,radius*.55)
			shot.Visible=false
			-- Optional firing frame and muzzle in the same artboard space as the actor.
			local launch = clips.launch and clips.launch[move]
			local delayTime = if launch then launch[1] / (24 * rate) else cue * .38
			task.delay(delayTime,function()
				if not root.Parent or not shot.Parent then return end
				if launch then
					local stage = src:FindFirstChild(id, true)
					if stage and stage:IsA("Frame") then
						local muzzle = Vector2.new(.5 + (launch[2]-180)/402, .905 + (launch[3]-335)/402)
						local origin = stage.AbsolutePosition + stage.AbsoluteSize * muzzle - field.AbsolutePosition
						shot.Position = UDim2.fromScale(origin.X/math.max(size.X,1), origin.Y/math.max(size.Y,1))
					end
				end
				shot.Visible=true
				tween:Create(shot,TweenInfo.new(cue-delayTime,Enum.EasingStyle.Linear),{Position=finish,Rotation=if spec.enemy then 180 else 0}):Play()
			end)
			debris:AddItem(shot,cue)
		end
		task.delay(cue,function()
			if not root.Parent then return end
			for _,key in {"Ripple","Flash"} do
				local fx=image(root,key)
				fx.ZIndex=37
				fx.Position=finish
				local w=if key=="Ripple" then radius*1.35 else radius*.92
				fx.Size=UDim2.fromOffset(w*.38,w*.38)
				tween:Create(fx,TweenInfo.new(.37/rate,Enum.EasingStyle.Quad),{Size=UDim2.fromOffset(w,w),Rotation=42,ImageTransparency=1}):Play()
			end
		end)
		return cue
	end
	function art.chill(field,dest,move,speed) return art.cast(field,dest,dest,move,speed) end
	return art
end
for id,spec in index do
	local list=if spec.hero then book.heroes else book.enemies
	list[id]=unit(id,spec)
end
-- The Fire Dancer replaces the body rig. Keep the existing spell art and contact times.
if book.heroes.Pyre then
	local spells = require(script.Parent:WaitForChild("PyreArt"))
	local dancer = book.heroes.Pyre
	dancer.cast = spells.cast
	dancer.impact = spells.impact
	dancer.attackCue = spells.impact("Attack")
end
-- Skater's full motion set: 25 moves on one embedded sheet (art/HeroSheets/Skater/Motion).
local slingshot: any = (book.heroes :: any).Skater
if slingshot then
	local skater = require(script.Parent:WaitForChild("MotionPlayer")).dress(slingshot, script.Parent:WaitForChild("SkaterMotion"), "Skater")
	if skater.motion then
		-- Frost on the target when the Chill really lands, and a gust behind the ally who was sped up.
		local function later(field, body, effect, move, speed)
			task.delay(skater.impact(move) / speed, function()
				if field.Parent and body.Parent then skater.effect(field, body, effect, speed) end
			end)
			return skater.impact(move) / speed
		end
		function skater.chill(field, body, move, speed) return later(field, body, "Chill", move, speed) end
		function skater.boost(field, body, move, speed) return later(field, body, "Boost", move, speed) end
	end
end
-- Mason's full motion set: 26 moves on one embedded sheet (art/HeroSheets/Mason/Motion).
local carver: any = (book.heroes :: any).Mason
if carver then
	local mason = require(script.Parent:WaitForChild("MotionPlayer")).dress(carver, script.Parent:WaitForChild("MasonMotion"), "Mason")
	if mason.motion then
		-- A small wall goes up in front of the ally who gets Mason's Shield, as the hit lands.
		function mason.wall(field, body, move, speed)
			local cue = mason.impact(move) / speed
			task.delay(cue, function()
				if field.Parent and body.Parent then mason.effect(field, body, "Wall", speed) end
			end)
			return cue
		end
	end
end
-- Falconer's full motion set: 25 moves on one embedded sheet (art/HeroSheets/Falconer/Motion).
local whistler: any = (book.heroes :: any).Falconer
if whistler then
	local falconer = require(script.Parent:WaitForChild("MotionPlayer")).dress(whistler, script.Parent:WaitForChild("FalconerMotion"), "Falconer")
	if falconer.motion then
		-- The Mark closes in on the target as Grumble hits.
		function falconer.mark(field, body, move, speed)
			local cue = falconer.impact(move) / speed
			task.delay(cue, function()
				if field.Parent and body.Parent then falconer.effect(field, body, "Mark", speed) end
			end)
			return cue
		end
	end
end
-- Brewer's full motion set: 25 moves on one embedded sheet (art/HeroSheets/Brewer/Motion).
local sleeper: any = (book.heroes :: any).Brewer
if sleeper then
	local brewer = require(script.Parent:WaitForChild("MotionPlayer")).dress(sleeper, script.Parent:WaitForChild("BrewerMotion"), "Brewer")
	if brewer.motion then
		-- A flask of her brew comes down to the ally who gets Rally, as the hit lands.
		function brewer.cheers(field, body, move, speed)
			local cue = brewer.impact(move) / speed
			task.delay(cue, function()
				if field.Parent and body.Parent then brewer.effect(field, body, "Cheers", speed) end
			end)
			return cue
		end
	end
end
-- Ice Fisher's full motion set: 25 moves on one embedded sheet (art/HeroSheets/IceFisher/Motion).
local angler: any = (book.heroes :: any).IceFisher
if angler then
	local fisher = require(script.Parent:WaitForChild("MotionPlayer")).dress(angler, script.Parent:WaitForChild("IceFisherMotion"), "IceFisher")
	if fisher.motion then
		-- A Chill ran out and the enemy is Marked: the hook closes on it.
		function fisher.bite(field, body, speed)
			fisher.effect(field, body, "Mark", speed)
		end
	end
end
-- Lancer's full motion set: 25 moves on one embedded sheet (art/HeroSheets/Lancer/Motion).
local rider: any = (book.heroes :: any).Lancer
if rider then
	local lancer = require(script.Parent:WaitForChild("MotionPlayer")).dress(rider, script.Parent:WaitForChild("LancerMotion"), "Lancer")
	if lancer.motion then
		-- Pierce: the thrust lands on the first enemy and its light goes on into the one behind. Returns when it gets there.
		function lancer.through(field, first, behind, speed)
			lancer.effect(field, first, "Pierce", speed, behind)
			return lancer.impact("Pierce") / speed
		end
	end
end
function book.forUnit(u)
	if u.defId=="Brute" and (u.slot or 1)%2==0 then return book.enemies.BruteBreaker end
	return book.enemies[u.defId] or book.heroes[u.defId]
end
function book.support(event,actor,target,field,move,speed)
	if not actor or not actor.art or not actor.art.shortlist or not target then return 0 end
	local k=event.type
	if k=="rallyGain" and actor.art.cheers then return 0 end -- Brewer: the battle screen hands over the flask instead
	if k=="shieldGain" and actor.art.wall then return 0 end -- Mason: the battle screen puts up the wall instead
	if k=="heal" or k=="extraTurn" or k=="shieldGain" or k=="rallyGain" or k=="cleanse" or k=="rescue" or k=="taunt"
		or (move=="Tangle" and (k=="burnApplied" or k=="poisonApplied" or k=="chillApplied" or k=="marked")) then
		local passive=if k=="rescue" then "UndoDefeat" elseif k=="cleanse" then "CleanseOnTurn" elseif k=="shieldGain" then "WindUp" else "Attack"
		return actor.art.cast(field,actor.body,target.body,move or passive,speed)
	end
	return 0
end
book.skills.TauntSkill=book.skills.Taunt
book.skills.MarkAfterChill = book.skills.FreezeChilled -- Ice Fisher's old passive icon
return book

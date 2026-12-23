--!nonstrict
-- Shared presentation for Tutorial and StoryScene. The callers own progression,
-- character animation, and the real input targets. This module never fires remotes.
local Kit = require(script.Parent:WaitForChild("UIKit"))
local make, pos, rgb = Kit.make, UDim2.fromScale, Color3.fromHex
local gold, ivory, mint = rgb("FFDB91"), rgb("FFF6E5"), rgb("9EF0D9")
local navy, dark = rgb("1C2B46"), rgb("091124")
local Dialogue = {}

local function frame(p, name, x, y, w, h, z, color)
	local o = make("Frame", {
		Name = name, Position = pos(x,y), Size = pos(w,h), ZIndex = z,
		BorderSizePixel = 0, BackgroundTransparency = color and 0 or 1, BackgroundColor3 = color or dark,
	})
	o.Parent = p
	return o
end

local function label(p, name, text, x, y, w, h, size, color, left)
	local t = Kit.label({
		Name = name, Text = text, Position = pos(x,y), Size = pos(w,h), MaxText = size,
		TextColor3 = color, TextWrapped = true, Outline = false, ZIndex = 5,
		TextXAlignment = left and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center,
	})
	t.Parent = p
	return t
end

local function surface(o, top, bottom, edge, radius)
	o.BackgroundColor3 = Color3.new(1,1,1)
	o.BackgroundTransparency = 0
	Kit.corner(radius or .09).Parent = o
	local rim = Kit.outline(1.8, edge)
	rim.Parent = o
	make("UIGradient", {Rotation = 90, Color = ColorSequence.new(top,bottom)}).Parent = o
end

local function mark(p,x,y,size,color)
	local d = frame(p,"Diamond",x,y,size,size,4,color)
	d.SizeConstraint = Enum.SizeConstraint.RelativeYY
	d.AnchorPoint = Vector2.new(.5,.5)
	d.Rotation = 45
end

local function rule(p,x,y,w,c)
	local bar = frame(p,"Fillet",x,y,w,.006,3,c)
	bar.Size = UDim2.new(w,0,0,math.max(1,Kit.px(1.5)))
	bar.BackgroundTransparency = .4
	mark(p,x,y,.035,c)
end

local function button(p, name, title, x, y, w, h, onPress)
	local b = make("TextButton", {
		Name = name, Text = "", Position = pos(x,y), Size = pos(w,h),
		AutoButtonColor = true, ZIndex = 9, BorderSizePixel = 0,
	})
	surface(b,rgb("304461"),rgb("101C35"),rgb("BDA678"),.17)
	label(b,"Caption",title,.06,.14,.88,.72,22,ivory)
	b.Parent = p
	b.Activated:Connect(onPress)
	return b
end

local function icon(p,key,x,y,size)
	local glyph = Kit.icon(key, {AnchorPoint=Vector2.new(.5,.5),Position=pos(x,y),
		Size=pos(size,size),SizeConstraint=Enum.SizeConstraint.RelativeYY,ZIndex=6})
	glyph.Parent=p
end

local function moonfall(card, name, who, isLeft, low)
	local narrator = name == ""
	card.Position = pos(narrator and .13 or (isLeft and .262 or .054), low and .723 or .675)
	card.Size = pos(narrator and .74 or .683, low and .235 or .267)
	local shadow = frame(card,"Shadow",0,.016,1,1,1,dark)
	surface(shadow,dark,dark,dark)
	local panel = frame(card,"Moonfall",0,0,1,1,2)
	surface(panel,rgb("273758"),rgb("0B162E"),rgb("DBB574"))
	local inset = frame(panel,"Inset",.008,.033,.984,.934,2)
	Kit.corner(.08).Parent = inset
	local stroke = Kit.outline(1,rgb("937D5C"))
	stroke.Transparency = .31
	stroke.Parent = inset
	for _,x in {.013,.987} do
		for _,y in {.062,.938} do mark(panel,x,y,.045,gold) end
	end
	if not narrator then
		local tag = frame(panel,"Nameplate",.042,-.158,.365,.322,6)
		surface(tag,rgb("3A507A"),rgb("172444"),rgb("E7BF78"),.18)
		local emblem = ({Guard="Units",Pyre="Summon",Player="Social",Herbalist="Heal",Morrow="TimekeeperShard"})[who] or "Modes"
		icon(tag,emblem,.126,.5,.75)
		mark(tag,.94,.5,.10,gold)
		local t = label(tag,"Speaker",name,.24,.12,.63,.76,31,gold,true)
		t.FontFace = Kit.TITLE_FONT
	else
		mark(panel,.5,0,.079,gold)
	end
	rule(panel,.056,.805,.55,rgb("D6B778"))
	return panel
end

local function fieldGuide(card, name, who, low)
	card.Position = low and pos(.27,.76) or pos(.19,.562)
	card.Size = low and pos(.58,.18) or pos(.62,.187)
	local panel = frame(card,"FieldGuide",0,0,1,1,2)
	surface(panel,rgb("173949"),rgb("0C2239"),mint,.15)
	local ring = frame(panel,"Portrait",.104,.5,.86,.86,4)
	ring.AnchorPoint = Vector2.new(.5,.5)
	ring.SizeConstraint = Enum.SizeConstraint.RelativeYY
	surface(ring,rgb("436777"),rgb("192C47"),gold,.5)
	-- On a narrow card (an upright phone) the portrait would run into the words: cap it at a fifth
	-- of the card's width.
	local function fitRing()
		local size = panel.AbsoluteSize
		if size.Y > 0 then
			local s = math.min(.86, .19 * size.X / size.Y)
			ring.Size = pos(s, s)
		end
	end
	panel:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitRing)
	fitRing()
	-- HeroArt has each hero's current art (newer ShortlistArt replaces some old <Hero>Art modules).
	local ok, portrait = pcall(function()
		local art = require(script.Parent:WaitForChild("HeroArt"))[who]
		return art and art.ready and art.icon(ring,0,.84)
	end)
	if not ok or not portrait then icon(ring,"Units",.5,.5,.71) end
	mark(ring,.15,.15,.075,ivory)
	mark(ring,.86,.85,.068,gold)
	local t = label(panel,"Speaker",name,.216,.07,.3,.28,28,mint,true)
	t.FontFace = Kit.TITLE_FONT
	rule(panel,.53,.216,.417,mint)
	return panel
end

-- The diagonal panel behind the actor stays separate so the portrait can animate.
local function riftbreak(card, name, left, warm)
	local primary = warm and rgb("FF6350") or rgb("A37BFF")
	local accent = warm and rgb("FFCF8B") or rgb("82F8ED")
	local burst = frame(card.Parent,"CutIn",left and -.09 or .705,.422,.39,.68,2,rgb("241740"))
	burst.Rotation = left and -9 or 9
	Kit.outline(5,primary).Parent = burst
	for i = 1,6 do
		local line = frame(burst,"SpeedLine",0,.06+i*.115,1,.004,1,primary)
		line.BackgroundTransparency = .65
		line.Rotation = (left and 1 or -1)*(i-3)*2
	end
	frame(burst,"Flash",0,.026,1,.013,1,accent)
	card.Position,card.Size = pos(left and .31 or .047,.67),pos(.644,.255)
	local panel = frame(card,"Riftbreak",0,0,1,1,2)
	surface(panel,rgb("24183C"),rgb("0B1023"),primary,.02)
	panel.Rotation = -2
	frame(panel,"SpeedLine",.032,.984,.57,.014,3,accent)
	local tag = frame(panel,"Nameplate",.026,-.175,.373,.36,6,rgb("281641"))
	tag.Rotation = -2
	Kit.outline(4,primary).Parent = tag
	frame(tag,"Flash",0,.954,.89,.045,2,accent)
	local t=label(tag,"Speaker",string.upper(name),.08,.065,.84,.84,39,ivory,true)
	t.Font = Enum.Font.BuilderSansExtraBold
	for i=1,3 do
		frame(panel,"Slash",.89+i*.022,.06,.012,.105,4,accent).Rotation = 23
	end
	return panel, burst
end

local function highlighted(text, key)
	if not key then return text end
	local keyword = ({AttackButton="Attack", SummonTen="Summon 10",Pull10="Summon 10",TurnOrder="bar"})[key] or key
	return (text:gsub(keyword,'<font color="#9EF0D9"><b>%0</b></font>',1))
end

function Dialogue.new(stage, onSkip, tutorial)
	local self = {history={}, modal=nil, burst=nil, box=nil, last=nil :: any}
	local card = frame(stage,"Dialogue",0,0,1,1,6)
	-- A caller that knows where its speakers stand can give the box its own spot, so they never
	-- cover each other: {x = width, y = height, top = top edge}, as shares of the stage, centred.
	local function keep()
		local box = self.box
		if box then
			card.Position = pos(box.left or (.5 - box.x/2), box.top)
			card.Size = pos(box.x, box.y)
		end
	end
	function self.place(box)
		self.box = box
		keep()
	end
	local top = tutorial and .113 or .087
	local title = frame(stage,"SceneTitle",.016,top,.205,.081,7)
	-- The battle's own top bar already names the tutorial fight (Earl, 2026-12-18: "first battle twice").
	title.Visible = not tutorial
	surface(title,rgb("243A59"),rgb("0C1830"),rgb("BDA678"),.14)
	icon(title,tutorial and "Modes" or "Campaign",.137,.5,.69)
	local chapter = label(title,"Chapter","",.276,.08,.684,.32,15,gold,true)
	local heading = label(title,"Heading","",.276,.41,.684,.49,23,ivory,true)
	heading.FontFace = Kit.TITLE_FONT

	local function dismiss()
		if self.modal then self.modal:Destroy() end
		self.modal = nil
	end
	function self.clear()
		dismiss()
		table.clear(self.history)
		card:ClearAllChildren()
		if self.burst then self.burst:Destroy() self.burst=nil end
	end
	local function open(log)
		if self.modal then return end
		local block=make("TextButton",{Name="DialogueOverlay",Text="",AutoButtonColor=false,
			BackgroundColor3=dark,BackgroundTransparency=.2,Size=pos(1,1),ZIndex=50,BorderSizePixel=0})
		self.modal=block
		block.Parent=stage.Parent
		local box=frame(block,log and "History" or "SkipPrompt",.5,.5,.62,log and .73 or .38,2)
		box.AnchorPoint=Vector2.new(.5,.5)
		surface(box,navy,dark,gold,.055)
		local cap=label(box,"Title",log and "Dialogue log" or (tutorial and "Skip tutorial?" or "Skip this scene?"),.06,.058,.88,log and .087 or .18,32,gold)
		cap.FontFace = Kit.TITLE_FONT
		if log then
			local scroller=make("ScrollingFrame",{Name="Lines",Position=pos(.055,.19),Size=pos(.89,.59),
				BackgroundTransparency=1,BorderSizePixel=0,CanvasSize=pos(0,0),AutomaticCanvasSize=Enum.AutomaticSize.Y,
				ScrollBarThickness=6,ScrollBarImageColor3=gold,ScrollingDirection=Enum.ScrollingDirection.Y})
			scroller.Parent=box
			make("UIListLayout",{Padding=UDim.new(0,12),SortOrder=Enum.SortOrder.LayoutOrder}).Parent=scroller
			for i=#self.history,1,-1 do
				local row=self.history[i]
				local item=label(scroller,"Entry","",0,0,.96,0,24,ivory,true)
				item.LayoutOrder=#self.history-i
				item.TextScaled=false
				item.TextSize=math.round(math.clamp(math.round(stage.AbsoluteSize.Y*.032),16,24)*Kit.textScale())
				item.AutomaticSize=Enum.AutomaticSize.Y
				item.RichText=true
				local safe=row.name:gsub("&","&amp;"):gsub("<","&lt;"):gsub(">","&gt;")
				item.Text='<font color="#FFDB91">'..safe..'</font>   '..row.text
			end
			button(box,"Return","Return",.33,.823,.34,.124,dismiss)
		else
			label(box,"Description",tutorial and "Leave the guide and continue on your own?" or "Move ahead to the next part of the story?",.08,.28,.84,.27,24,ivory)
			button(box,"Cancel","Keep reading",.09,.647,.39,.23,dismiss)
			button(box,"Confirm","Skip",.52,.647,.39,.23,function()
				dismiss()
				onSkip()
			end)
		end
	end
	local log = button(stage,"Log","Log",.809,top,.081,.073,function() open(true) end)
	local skip = button(stage,"Skip","Skip",.902,top,.082,.073,function() open(false) end)
	-- An upright phone is too narrow for the wide-screen top bar: give the title and buttons more of
	-- the width and less of the height there.
	local function fitTop()
		local size = stage.AbsoluteSize
		if size.Y <= 0 then return end
		local tall = size.X / size.Y < 1.2
		local y = if tall then (if tutorial then .215 else .06) else top
		title.Position, title.Size = pos(.016, y), if tall then pos(.56, .055) else pos(.205, .081)
		log.Position, log.Size = if tall then pos(.6, y) else pos(.809, top), if tall then pos(.18, .05) else pos(.081, .073)
		skip.Position, skip.Size = if tall then pos(.8, y) else pos(.902, top), if tall then pos(.184, .05) else pos(.082, .073)
		if tutorial and self.last and self.last.low then
			-- The Summon page is behind these lines: the buttons sit in its gap between the titles and the gem
			-- count, or on a phone held upright between Back and the gem count. Sizes are the hub page's own.
			-- The page's own place on the screen counts notches, Roblox's top bar and the home bar.
			local hub = game:GetService("Players").LocalPlayer.PlayerGui:FindFirstChild("RiftfallHubView")
			local page = hub and hub:FindFirstChild("Content")
			if page and page.AbsoluteSize.X > 1 then
				local upright = page.Size.X.Offset < 1000
				local k = page.AbsoluteSize.X / page.Size.X.Offset
				local at = page.AbsolutePosition - stage.AbsolutePosition
				local width, gap = if upright then 152 else 180, 10
				local fromLeft, fromTop = if upright then 300 else 1400, if upright then 42 else 116
				for i, b in { log, skip } do
					b.Position = pos((at.X + (fromLeft + (i - 1) * (width + gap)) * k) / size.X, (at.Y + fromTop * k) / size.Y)
					b.Size = pos(width * k / size.X, 78 * k / size.Y)
				end
			end
		end
	end
	stage:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitTop)
	fitTop()

	function self.reshow()
		if self.last then self.show(self.last) end
	end
	function self.show(options)
		self.last = options
		fitTop()
		if self.burst then self.burst:Destroy() self.burst=nil end
		card:ClearAllChildren()
		local name,who=options.name,options.who
		local kind=options.kind
		chapter.Text=options.chapter
		heading.Text=options.heading
		local last=self.history[#self.history]
		local speaker=name=="" and "Narrator" or name
		if not last or last.name~=speaker or last.text~=options.text then
			table.insert(self.history,{name=speaker,text=options.text})
		end
		local panel
		if kind=="FieldGuide" then
			panel=fieldGuide(card,name,who,options.low)
		elseif kind=="Riftbreak" then
			panel,self.burst=riftbreak(card,name,options.left,who=="Pyre")
		else
			panel=moonfall(card,name,who,options.left,options.low)
		end
		keep()
		local compact=kind=="FieldGuide"
		local y=compact and .37 or .201
		local line=label(panel,"Line","",compact and .216 or .057,y,compact and .745 or .884,
			compact and (options.tap and .405 or .53) or .49,compact and 29 or 33,ivory,true)
		line.RichText=true
		line.Text=highlighted(options.text,options.look)
		if name=="" then line.FontFace = Kit.TITLE_FONT end
		if options.tap then
			label(panel,"Hint","Tap to continue  ▼",.632,.766,.331,.175,20,compact and mint or gold)
		end
	end
	return self
end
return Dialogue

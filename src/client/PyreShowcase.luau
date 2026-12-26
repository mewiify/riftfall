-- Preview controls only. Actual combat continues to use the project's server decisions.
local UI = require(script.Parent.UIKit)
local HeroArt = require(script.Parent:WaitForChild("HeroArt"))
local Pyre, Guard, Drummer, Alchemist, Sniper = HeroArt.Pyre, HeroArt.Guard, HeroArt.Drummer, HeroArt.Alchemist, HeroArt.Sniper
local Skater, Herbalist, Stoker, Warden, Tracker = HeroArt.Skater, HeroArt.Herbalist, HeroArt.Stoker, HeroArt.Warden, HeroArt.Tracker
-- Heroes whose title says more than their suggested row.
local ROLES = {Pyre="FIRE MAGE", Warden="GUARDIAN", Herbalist="SUPPORT", FrostKnight="EITHER ROW", Riftwalker="EITHER ROW"}
-- Heroes whose moves reach past the picture panel: a smaller size and a new centre keep them inside it.
local WIDE = {Lancer={scale=.78, position=UDim2.fromScale(.385,.61)}}
local Keywords = require(script.Parent.Keywords)
local Combat = game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Combat")
local Effects = require(Combat:WaitForChild("Effects"))
local Evolutions = require(Combat:WaitForChild("Evolutions"))
local function add(parent, item)
	item.Parent = parent
	return item
end
local gold = Color3.fromRGB(255,201,104)
local ivory = Color3.fromRGB(255,246,225)
local light = Color3.fromRGB(208,194,218)
local plum = Color3.fromRGB(47,36,59)
local berry = Color3.fromRGB(109,48,64)
local function label(parent, x,y,w,h,str,sz,color)
	return add(parent,UI.label({
		Text=str, MaxText=sz, TextColor3=color, TextXAlignment=Enum.TextXAlignment.Left,
		Position=UDim2.fromScale(x,y), Size=UDim2.fromScale(w,h), TextWrapped=true,
	}))
end
local function btn(parent,x,y,w,h,str,c)
	return add(parent,UI.button({
		Text=str,MaxText=18,Position=UDim2.fromScale(x,y),Size=UDim2.fromScale(w,h),
		BackgroundColor3=c,TextColor3=ivory,TextWrapped=true,
	}))
end
-- `owned` is the player's copy of the hero (mult, stars, evo). Without it the level 1 numbers show.
return function(root,hero,owned)
	local mult = owned and owned.mult or 1
	local shown = if owned and owned.evo then Evolutions.def(hero, hero.id.."."..owned.evo) else hero
	local passiveText = Effects.passiveText(shown.passive, owned and owned.stars)
	local sniper = hero.id == "Sniper"
	local duelist = hero.id == "Duelist"
	local rift = hero.id == "Riftwalker"
	local storm = hero.id == "StormCaller"
	local drummer = hero.id == "Drummer"
	local keeper = hero.id == "Beekeeper"
	local acrobat = hero.id == "Acrobat"
	local frost = hero.id == "FrostKnight"
	local alchemist = hero.id == "Alchemist"
	local scout = hero.id == "Tracker"
	local guard = hero.id == "Guard"
	local skater = hero.id == "Skater"
	local brawler = hero.id == "Brawler"
	local herb = hero.id == "Herbalist"
	local furnace = hero.id == "Stoker"
	local guardian = hero.id == "Warden"
	local Art = HeroArt[hero.id]
	local pane = add(root,UI.make("Frame",{
		Name="PyreShowcase",Size=UDim2.fromScale(1,1),BackgroundColor3=UI.COLORS.bg,ZIndex=60,Active=true,
	}))
	local content = UI.stage(pane)
	local left = add(content,UI.make("Frame",{BackgroundColor3=plum,BorderSizePixel=0},{UI.corner(.055)}))
	local right = add(content,UI.make("Frame",{BackgroundTransparency=1}))
	local function layout()
		local tall = root.AbsoluteSize.Y > root.AbsoluteSize.X
		left.Position = if tall then UDim2.fromScale(.05,.065) else UDim2.fromScale(.045,.095)
		left.Size = if tall then UDim2.fromScale(.9,.37) else UDim2.fromScale(.395,.85)
		right.Position = if tall then UDim2.fromScale(.055,.45) else UDim2.fromScale(.48,.09)
		right.Size = if tall then UDim2.fromScale(.89,.53) else UDim2.fromScale(.475,.86)
	end
	layout()
	local resize = root:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	pane.Destroying:Once(function() resize:Disconnect() end)
	local stage = add(left,UI.make("Frame",{Size=UDim2.fromScale(1,.84),BackgroundTransparency=1}))
	local wide = WIDE[hero.id]
	local actor = Art.actor(stage,if wide then wide.scale elseif frost then .9 else 1.08)
	local body = wide and stage:FindFirstChild(hero.id)
	if wide and body and body:IsA("GuiObject") then body.Position = wide.position end
	if not actor then
		label(stage,.08,.18,.84,.6,"Art unavailable. Check Studio Output for the image error.",21,ivory)
	end
	local function play(clip)
		if actor then
			actor.play(clip,1)
			if Art.shortlist then return end
			if Art == Pyre and (clip == "Flare" or clip == "Detonate") then
				Pyre.cast(stage,stage,stage,clip,1)
			end
			if sniper and clip ~= "Hit" then Sniper.cast(stage,stage,stage,clip,1) end
			if alchemist and clip ~= "Hit" then Alchemist.cast(stage,stage,stage,clip,1) end
			if scout and (clip == "Attack" or clip == "Ability") then
				Tracker.cast(stage,stage,stage,if clip == "Ability" then "Volley" else "Attack",1)
			end
			if skater and (clip == "Attack" or clip == "Glide") then Skater.cast(stage,stage,stage,clip,1) end
			if herb and (clip == "Attack" or clip == "Regen") then Herbalist.cast(stage,stage,stage,clip,1) end
			if furnace and (clip == "Attack" or clip == "Forge" or clip == "Empowered") then
				Stoker.cast(stage,stage,stage,clip,1)
			end
			if guardian and (clip == "Taunt" or clip == "Bulwark") then
				Warden.cast(stage,stage,stage,clip,1)
			end
			if guard and clip == "Protect" then Guard.cast(stage,stage,stage,clip,1) end
		end
	end
	btn(left,.065,.835,.41,.125,if scout then "Poison sweep" else "Attack",berry).Activated:Connect(function() play("Attack") end)
	btn(left,.525,.835,.41,.125,"Take hit",UI.COLORS.panelLight).Activated:Connect(function() play("Hit") end)
	local role = ROLES[hero.id] or (if hero.row == "Front" then "FRONTLINE" else "BACK ROW")
	label(right,0,0,.99,.06,"RIFTFALL     /     "..string.upper(hero.rarity).."     /     "..role,15,gold)
	local title = label(right,0,.065,.43,.145,hero.name,if storm or rift then 41 else 54,ivory)
	title.Font = Enum.Font.Antique
	label(right,.42,.075,.57,.1,string.format("%d HP    %d ATK    %d SPD",math.floor(shown.hp*mult),math.floor(shown.atk*mult),shown.spd),18,light)
	if Art == HeroArt.Baker or Art.shortlist or duelist or rift or storm or drummer or keeper or frost or acrobat then
		local box = add(right,UI.make("Frame",{BackgroundTransparency=1,Position=UDim2.fromScale(.01,.195),Size=UDim2.fromScale(.1,.11)}))
		Art.icon(box,Art.passiveIndex or (if rift then 4 else 3))
		if Art == HeroArt.Baker or Art.shortlist or duelist then
			local trigger = add(box,UI.make("TextButton",{Name="PreviewCounter",Text="",BackgroundTransparency=1,Size=UDim2.fromScale(1,1),ZIndex=5}))
			trigger.Activated:Connect(function() play(hero.passive.id) end)
		end
	end
	local passive = label(right,if Art == HeroArt.Baker or Art.shortlist or duelist or rift or storm or drummer or keeper or frost or acrobat then .125 else 0,.205,if Art == HeroArt.Baker or Art.shortlist or duelist or rift or storm or drummer or keeper or frost or acrobat then .87 else 1,.09,Keywords.mark(passiveText),18,ivory)
	passive.RichText = true
	Keywords.attach(passive)
	for i,ability in shown.abilities do
		local row = btn(right,0,.32+(i-1)*.155,1,.14,"",plum)
		row.Name = ability.id
		local iconBox = add(row,UI.make("Frame",{
			BackgroundTransparency=1,Position=UDim2.fromScale(.016,.06),Size=UDim2.fromScale(.14,.88),
		}))
		Art.icon(iconBox,i)
		label(row,.18,.06,.46,.39,ability.name,19,gold)
		local cd = label(row,.62,.08,.34,.33,"CD  "..ability.cooldown,14,light)
		cd.TextXAlignment = Enum.TextXAlignment.Right
		local desc = label(row,.18,.45,.79,.5,Keywords.mark(ability.text),16,ivory)
		desc.RichText = true
		Keywords.attach(desc)
		desc.Font = Enum.Font.BuilderSans
		row.Activated:Connect(function() play(if Art == HeroArt.Baker or Art.shortlist or duelist or rift or storm or keeper or acrobat or frost or alchemist or sniper or guardian or guard or Art == Pyre then ability.id else "Ability") end)
	end
	if drummer then
		local row = btn(right,0,.34,1,.16,"",plum)
		row.Name="Rally"
		local box = add(row,UI.make("Frame",{BackgroundTransparency=1,Position=UDim2.fromScale(.016,.06),Size=UDim2.fromScale(.14,.88)}))
		Drummer.icon(box,3)
		label(row,.19,.08,.77,.4,"Rally",19,gold)
		label(row,.19,.48,.8,.44,"Opening passive   /   Front row",16,ivory)
		row.Activated:Connect(function() play("Rally") end)
	elseif guard then
		local row = btn(right,0,.49,1,.14,"",plum)
		row.Name = "ShieldBash"
		local box = add(row,UI.make("Frame",{BackgroundTransparency=1,Position=UDim2.fromScale(.016,.06),Size=UDim2.fromScale(.14,.88)}))
		Guard.icon(box,3)
		label(row,.18,.06,.78,.39,"Shield bash",19,gold)
		label(row,.18,.45,.79,.5,"Normal attack",16,ivory)
		row.Activated:Connect(function() play("Attack") end)
	elseif brawler then
		local names = {"Punch", "Fury", "Ground slam"}
		local hints = {"Above 75% HP", "Above 50% through 75% HP", "50% HP or less"}
		for i,clip in {"Attack","Fury","Slam"} do
			local row = btn(right,0,.318+(i-1)*.15,1,.135,"",plum)
			row.Name = clip
			local box = add(row,UI.make("Frame",{BackgroundTransparency=1,Position=UDim2.fromScale(.015,.04),Size=UDim2.fromScale(.16,.92)}))
			Art.icon(box,i)
			label(row,.19,.06,.8,.45,names[i],19,gold)
			label(row,.19,.49,.8,.44,"Attack animation   /   "..hints[i],15,ivory)
			row.Activated:Connect(function() play(clip) end)
		end
	elseif skater then
		for i,clip in {"Attack","Glide"} do
			local row = btn(right,0,.33+(i-1)*.18,1,.16,"",plum)
			row.Name = clip
			local box = add(row,UI.make("Frame",{BackgroundTransparency=1,Position=UDim2.fromScale(.015,.04),Size=UDim2.fromScale(.16,.92)}))
			Art.icon(box,i)
			label(row,.19,.05,.79,.43,if i==1 then "Snowball sling" else "Ice glide",19,gold)
			label(row,.19,.48,.79,.44,if i==1 then "Normal attack   /   Applies Chill" else "Attack against a Chilled target",15,ivory)
			row.Activated:Connect(function() play(clip) end)
		end
	elseif herb then
		for i,clip in {"Attack","Regen"} do
			local row = btn(right,0,.33+(i-1)*.18,1,.16,"",plum)
			row.Name = clip
			local box = add(row,UI.make("Frame",{BackgroundTransparency=1,Position=UDim2.fromScale(.015,.04),Size=UDim2.fromScale(.16,.92)}))
			Art.icon(box,i)
			label(row,.19,.05,.79,.43,if i==1 then "Dew strike" else "Regen",19,gold)
			label(row,.19,.48,.79,.44,if i==1 then "Normal attack" else "On attack, heals the weakest ally over time",15,ivory)
			row.Activated:Connect(function() play(clip) end)
		end
	elseif furnace then
		local names = {"Blast punch", "Forge", "Eruption"}
		local hints = {"Normal attack   /   Applies Burn", "Alternate normal attack   /   Applies Burn", "Extra damage to enemies an ally Burned"}
		for i,clip in {"Attack","Forge","Empowered"} do
			local row = btn(right,0,.318+(i-1)*.15,1,.135,"",plum)
			row.Name = clip
			local box = add(row,UI.make("Frame",{BackgroundTransparency=1,Position=UDim2.fromScale(.015,.04),Size=UDim2.fromScale(.16,.92)}))
			Art.icon(box,i)
			label(row,.19,.06,.8,.45,names[i],19,gold)
			label(row,.19,.49,.8,.44,hints[i],15,ivory)
			row.Activated:Connect(function() play(clip) end)
		end
	elseif scout then
		local badge = add(right,UI.make("Frame",{BackgroundTransparency=1,Position=UDim2.fromScale(.01,.51),Size=UDim2.fromScale(.14,.15)}))
		Art.icon(badge,2)
		label(right,.18,.51,.8,.15,"Poison + Mark   /   Every hit",18,gold)
	end
	label(right,0,.79,1,.065,hero.rowBuffText,15,light)
	local close = btn(right, 0, .88, 1, .11, "Back", berry)
	close.Activated:Connect(function()
		pane:Destroy()
	end)
	return pane
end

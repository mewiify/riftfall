const fs=require('fs')
const root=process.argv[2]+'/'
function edit(name,fn){
 const file=root+name+'.luau'
 let s=fs.readFileSync(file,'utf8')
 const sub=(a,b)=>{if(!s.match(typeof a==='string'?/$/:a)||typeof a==='string'&&!s.includes(a))throw Error(a);s=s.replace(a,b)}
 fn(sub)
 fs.writeFileSync(file,s)
}
function registry(r){
 r('local Art = require(script.Parent:WaitForChild("PyreArt"))',`local Art = require(script.Parent:WaitForChild("PyreArt"))
local Tracker = require(script.Parent:WaitForChild("TrackerArt"))
local visuals: {[string]: any} = {Pyre = Art, Tracker = Tracker}
local function hasArt(id: string): boolean
	return visuals[id] ~= nil and visuals[id].ready
end`)
}
edit('BattleUI.client',r=>{
 registry(r)
 r('Pyre uses','Pyre and Tracker use')
 r('local cardActor = Art.actor(cardArt, 1.12)','')
 r('local pyre = defId == "Pyre" and cardActor ~= nil',`local pyre = hasArt(defId)
	cardArt:ClearAllChildren()
	if pyre then visuals[defId].actor(cardArt,if defId == "Tracker" then .96 else 1.12) end`)
 r(/\bpyre\b/g,'withArt')
 r(/u.defId == "Pyre" and Art.ready/g,'hasArt(u.defId)')
 r('actor = Art.actor(body, PYRE_BATTLE_SCALE)','actor = visuals[u.defId].actor(body, if u.defId == "Tracker" then 1.72 else PYRE_BATTLE_SCALE)')
 r('body:FindFirstChild("Pyre")','body:FindFirstChild(u.defId)')
 r('0.5 - (PYRE_BATTLE_SCALE - 1.39) / 2','if u.defId == "Tracker" then .32 else 0.5 - (PYRE_BATTLE_SCALE - 1.39) / 2')
 r(/Art.icon\(/g,'visuals[u.defId].icon(')
 r('actor = actor,','actor = actor,\n\t\t\tart = visuals[u.defId],')
 r('local big = move == "Flare"','local big = move == "Volley" or move == "Flare"')
 r('impact = Art.cast','impact = cards[source].art.cast')
})
edit('HubUI.client',r=>{
 registry(r)
 r('local function openPyre()','local function openPreview(id: string)')
 r('showPyre(gui, HeroData.Pyre)','showPyre(gui, HeroData[id])')
 r('preview.Activated:Connect(openPyre)',`preview.Activated:Connect(function() openPreview("Pyre") end)
	if Tracker.ready then
		preview.Position = UDim2.fromScale(.555,.8)
		editTeamButton.Size = UDim2.fromScale(.215,.15)
		preview.Size = UDim2.fromScale(.05,.15)
		local tracker = button({
			Name = "PreviewTracker", Text = "Tracker", ZIndex = 6, MaxText = 17,
			Position = UDim2.fromScale(.61,.8), Size = UDim2.fromScale(.066,.15),
			BackgroundColor3 = Color3.fromRGB(62,91,48),
		})
		tracker.Parent = campaignPanel
		tracker.Activated:Connect(function() openPreview("Tracker") end)
	end`)
 r('Art.actor(artStage, 1.12)','')
 r('artButton.Activated:Connect(openPyre)','artButton.Activated:Connect(function() if selectedHero then openPreview(selectedHero) end end)')
 r(/([hr]).id == "Pyre" and Art.ready/g,'hasArt($1.id)')
 for(let k of ['h','r'])r('Art.icon(portrait, 0)', 'visuals['+k+'.id].icon(portrait, 0)')
 r('artButton.Visible = showArt',`artButton.Visible = showArt
	artStage:ClearAllChildren()
	if showArt and h then visuals[h.id].actor(artStage, if h.id == "Tracker" then .96 else 1.12) end`)
})
edit('PyreShowcase',r=>{
 r('local Art = require(script.Parent.PyreArt)','local Pyre = require(script.Parent.PyreArt)\nlocal Tracker = require(script.Parent.TrackerArt)')
 r('return function(root,hero)',`return function(root,hero)
	local scout = hero.id == "Tracker"
	local Art = if scout then Tracker else Pyre`)
 r('Art.actor(stage,1.08)','Art.actor(stage,if scout then .96 else 1.08)')
 r('"RIFTFALL     /     LEGENDARY', 'if scout then "RIFTFALL     /     RARE     /     POISON SCOUT" else "RIFTFALL     /     LEGENDARY')
 r('label(right,0,.79',`if scout then
		local badge = add(right,UI.make("Frame",{BackgroundTransparency=1,Position=UDim2.fromScale(.01,.51),Size=UDim2.fromScale(.14,.15)}))
		Art.icon(badge,7)
		label(right,.18,.51,.8,.15,"Mark   /   Normal attack",18,gold)
	end
	label(right,0,.79`)
})

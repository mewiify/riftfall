const fs=require('fs')
let s=fs.readFileSync('../brawler/BrawlerArt/init.luau','utf8').replaceAll('Brawler','Stoker').replaceAll('Fury','Forge').replaceAll('Slam','Empowered')
s=s.replace('head, plume and collar','face, hair and collar').replace('506,y=239,size=549','460,y=202,size=580').replace(/local PORTRAIT_LAYERS = .*/,'local PORTRAIT_LAYERS = {Hair=true, Back=true, Head=true, Costume=true, Sleeve=true}').replace('1 punch, 2 fury, 3 slam','1 sweep, 2 forge, 3 eruption').replace(/local pivots = .*\n/,'').replace(/\tlocal armPose = .*\n/,'').replace(/local elbowX,elbowY = .*/,'local hammer = nil').replace(/\t\t\tif view.Name == "Forearm"[\s\S]*?-- Expressions/,'\t\t\t-- Expressions').replace(' and (view.Name ~= "Forearm" or from[4] == armPose)','').replace('view.Rotation, armPose, view.Size','view.Rotation, view.Size').replace('from[5],width','from[4],width').replace('from[6],height','from[5],height').replace(/-- Reattach[\s\S]*?view.Position = UDim2.fromScale\(x \/ 1440/, `-- Solve the grip after interpolation so the handle stays inside the fist.
			if view.Name == "Hammer" then
				hammer = view
			elseif view.Name == "Grip" and hammer then
				local gx,gy = offset(width,height,angle,81/327,73/276)
				local hx,hy = offset(hammer.Size.X.Scale*1440,hammer.Size.Y.Scale*1440,hammer.Rotation,324/1159,380/642)
				hammer.Position = UDim2.fromScale((x+gx-hx)/1440,(y+gy-hy)/1440)
			end
			view.Position = UDim2.fromScale(x / 1440`).replace(/-- Visual variants[\s\S]*?local contact/,'-- The server selects double damage. These are the contact times of the three clips.\nlocal contact').replaceAll('slam','eruption')
fs.writeFileSync('StokerArt/init.luau',s)
const c=process.argv[2]+'/'
const read=n=>fs.readFileSync(c+n+'.luau','utf8').replaceAll('\r','')
let ui=read('PyreShowcase'),b=read('BattleUI.client')
let branch=ui.slice(ui.indexOf('elseif brawler then\n'),ui.indexOf('elseif skater then\n'))
if(!branch.includes('Ground slam'))throw Error('showcase')
branch=branch.replace('brawler','furnace').replace('{"Punch", "Fury", "Ground slam"}','{"Hammer sweep", "Forge", "Eruption"}').replace(/local hints = .*/,'local hints = {"Normal attack   /   Applies Burn", "Alternate normal attack   /   Applies Burn", "Double damage against Burning enemies"}').replace('{"Attack","Fury","Slam"}','{"Attack","Forge","Empowered"}').replace('"Attack animation   /   "..','')
ui=ui.replace('if furnace and (clip == "Attack" or clip == "Empowered")','if furnace and (clip == "Attack" or clip == "Forge" or clip == "Empowered")').replace('COMMON     /     STOKER','COMMON     /     BACK ROW').replace(/elseif furnace then\n[\s\S]*?elseif scout then\n/,branch+'elseif scout then\n')
b=b.replace(/(elseif card.art == Stoker then[\s\S]*?)(\t+card.actor.play\(move,speed\))/, `$1					if move == "Attack" then
						-- Alternate normal attack drawings per Stoker. The combo takes priority.
						if card.forgeNext then move = "Forge" end
						card.forgeNext = not card.forgeNext
					end
$2`)
if(!b.includes('card.forgeNext')||!ui.includes('Hammer sweep')||ui.includes('Coal toss'))throw Error('integration')
fs.writeFileSync('PyreShowcase.luau',ui);fs.writeFileSync('BattleUI.client.luau',b)

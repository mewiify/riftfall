const fs=require('fs')
const read=n=>fs.readFileSync(n,'utf8').replaceAll('\r','')
let client=read('BattleUI.original'),server=read('BattleService.original')
const rep=(s,match,r)=>{if(!s.includes(match))throw Error(match);return s.replace(match,r)}
const c=(a,b)=>client=rep(client,a,b)
const s=(a,b)=>server=rep(server,a,b)
const span=(t,a,b,r)=>{const i=t.indexOf(a),j=t.indexOf(b,i+1);if(i<0||j<0)throw Error(a);return t.slice(0,i)+r+t.slice(j)}
server=span(server,'local Progression =','local TURN_START_DELAY','local FightData = require(Shared.Combat.FightData)\n\n')
server=span(server,'\tlocal data = PlayerData.get','\tsession.running = true',`
    local stage = FightData[stageIndex]
    local battle = BattleEngine.new(stage.team, stage.enemies, nil)
`)
s('name = "Stage " .. stage.name','name = stage.name')
server=span(server,'\t\t\t-- Placeholder reward','\t\t\tbreak\n\t\tend\n\tend\n\tsession.running',`            send(session, { type = "end", result = result, fight = stageIndex, turns = battle.round })
`)
server=span(server,'\t\tlocal index = math.floor(value)','\t\ttask.spawn(runBattle',`        local index = math.floor(value)
        if index ~= 3 and index ~= 4 then return end
`)
s('-- Runs campaign battles on the server (D-069). The client only animates and sends choices.','-- Isolated practice only. No profiles, rewards, or persistence.')
s('local FightData = require(Shared.Combat.FightData)','local FightData = require(Shared:WaitForChild("Combat"):WaitForChild("FightData"))')
c('local COLORS = UIKit.COLORS',`local Art = require(script.Parent:WaitForChild("PyreArt"))
local showcase = require(script.Parent:WaitForChild("PyreShowcase"))
local COLORS = UIKit.COLORS`)
c('body.Parent = frame',`body.Parent = frame
        local actor = nil
        if u.defId == "Pyre" and Art.ready then
            body.BackgroundTransparency = 1
            actor = Art.actor(body,1.4)
        end`)
c('body = body,','body = body,\n            actor = actor,')
c('face.Parent = frame',`face.Parent = frame
        if u.defId == "Pyre" and Art.ready then
            face.BackgroundTransparency = 1
            Art.icon(face,0,1.15)
        end`)
c('dot.Parent = dotsRow',`dot.Parent = dotsRow
            if u.defId == "Pyre" and Art.ready then
                local icon = Art.icon(dot,i,.9)
                if icon then icon.Name = "SpellIcon" end
            end`)
c('local ability = defFor(u.defId).abilities[i]',`local ability = defFor(u.defId).abilities[i]
                local icon = dot:FindFirstChild("SpellIcon") :: ImageLabel?
                if icon then icon.Visible = cd == 0 end`)
c('dot.Text = string.sub(ability.name, 1, 1)',`dot.Text = if icon then "" else string.sub(ability.name, 1, 1)
                    if icon then dot.BackgroundColor3 = Color3.fromRGB(106,47,56) end`)
c('local function playEvents(events: { any })',`local function playEvents(events: { any })
    local move = ""
    local source = nil
    for _,event in events do
        if event.type == "attack" or event.type == "ability" then
            local card = cards[event.source]
            if card and card.actor then
                move = event.name or "Attack"
                source = event.source
                local big = move == "Flare" or move == "Detonate"
                card.actor.play(if big then "Ability" else "Attack", speed)
            end
        elseif event.type == "damage" and event.amount > 0 then
            local target = cards[event.target]
            if target and target.actor then target.actor.play("Hit",speed) end
        end
        if source and event.source == source and event.target and cards[event.target] then
            if (move == "Flare" and event.type == "burnApplied")
                or (move ~= "Flare" and event.type == "damage") then
                Art.cast(battlefield,cards[source].body,cards[event.target].body,move,speed)
            end
        end
    end`)
c('lunge(e.source)','if not (cards[e.source] and cards[e.source].actor) then lunge(e.source) end')
client=span(client,'for _, b in { settingsButton','-- Center: battlefield',`-- The preview uses only the existing battle controls.
settingsButton.Visible = false
eventsButton.Visible = false
leftColumn.Visible = false
menuButton.Visible = false

`)
client=span(client,'-- Phone layout:', '-- Server messages',`-- The two practice fights are launched from the art viewer.
local gallery = showcase(root, HeroData.Pyre, function(fight)
    battleAction:FireServer("start",fight)
end)
local back = button({Position=UDim2.fromScale(.01,.32),Size=UDim2.fromScale(.11,.09),Text="Pyre",MaxText=16,Visible=false})
back.Parent = root
back.Activated:Connect(function()
    back.Visible = false
    gallery.Visible = true
end)

`)
c('if kind == "start" then','if kind == "start" then\n        back.Visible = false\n        gallery.Visible = false')
c('elseif kind == "end" then','elseif kind == "end" then\n        back.Visible = true')
c('local actor = nil','local actor: any = nil')
c('local source = nil','local source: string? = nil')
fs.writeFileSync('studio/src/client/BattleUI.client.luau',client)
fs.writeFileSync('studio/src/server/Practice.server.luau',server)
console.log(server.slice(850,3000))


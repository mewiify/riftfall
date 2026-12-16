const fs=require('fs')
const root='integration/src/client/'
let path=root+'BattleUI.client.luau',b=fs.readFileSync(path,'utf8')
b=b.replace('local function playEvents(events: { any })','local function playAnimations(events: { any }): number\n\tlocal impact = 0')
.replace('Art.cast(battlefield,cards[source].body,cards[event.target].body,move,speed)','impact = Art.cast(battlefield, cards[source].body, cards[event.target].body, move, speed)')
.replace('\tlocal lines = {}\n\tfor _, e in events do',`\treturn impact
end

local function playEvents(events: { any })
\tlocal lines = {}
\tfor _, e in events do`)
.replace('battleEvent.OnClientEvent:Connect(function(message: { [string]: any })\n\tlocal kind = message.type',`-- A new server state supersedes a pending impact if the client falls behind.
local revision = 0
battleEvent.OnClientEvent:Connect(function(message: { [string]: any })
\trevision += 1
\tlocal currentRevision = revision
\tlocal kind = message.type`)
.replace('\t\tplayEvents(message.events)\n\t\trender(message.state)',`\t\tlocal impact = playAnimations(message.events)
\t\tif impact > 0 then
\t\t\ttask.wait(impact)
\t\t\tif currentRevision ~= revision then return end
\t\tend
\t\tplayEvents(message.events)
\t\trender(message.state)`)
if(!b.includes('return impact')||!b.includes('task.wait(impact)'))throw Error('Missing timing')
fs.writeFileSync(path,b)
path=root+'PyreArt/init.luau'
let a=fs.readFileSync(path,'utf8').replace('not dest then return end','not dest then return 0 end').replace('local delayTime = if symbol == 3 then .285 else .52','local delayTime = if symbol == 3 then .285 else .52\n\tlocal travelTime = .18').replace('TweenInfo.new(.18/speed','TweenInfo.new(travelTime/speed').replace('\t\tfly:Play()\n\tend)\nend','\t\tfly:Play()\n\tend)\n\treturn (delayTime + travelTime) / speed\nend')
if(!a.includes('return (delayTime'))throw Error('Missing impact')
fs.writeFileSync(path,a)

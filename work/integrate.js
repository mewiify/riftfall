const fs=require("fs")
const root='integration/src/client/'
function read(n){return fs.readFileSync(n,'utf8').replaceAll('\r','')}
function write(n,file){fs.writeFileSync(root+n+'.luau',file.replace(/^ +/gm,a=>'\t'.repeat(a.length/4)).trimEnd()+'\n')}
function change(str,x,y){if(!str.includes(x))throw Error(x);return str.replace(x,y)}
let b=read('studio/src/client/BattleUI.client.luau')
let original=read('baseline/client/BattleUI.client.luau')
function restore(begin,end){
 b=b.slice(0,b.indexOf(begin))+original.slice(original.indexOf(begin),original.indexOf(end))+b.slice(b.indexOf(end))
}
restore('local function showToast','-- Center: battlefield')
restore('autoButton.Activated:Connect','-- Server messages')
b=b.slice(0,b.indexOf('-- Server messages'))+original.slice(original.indexOf('-- Server messages'))
b=change(b,'local showcase = require(script.Parent:WaitForChild("PyreShowcase"))\n','')
b=change(b,'-- Placeholder shapes for now (D-074).','-- Pyre uses sprite art. Other units retain their prototype shapes.')
b=change(b,'local art_dummy'.replace('local art_dummy','local actor: any = nil'),'local actor = nil')
b=change(b,'actor = Art.actor(body,1.4)','actor = Art.actor(body, 1.39)')
b=change(b,'local cardText = make','local cardArt = make("Frame", {\n\tName = "PyrePreview", BackgroundTransparency = 1, Visible = false, ZIndex = 31,\n\tPosition = UDim2.fromScale(0, 0.05), Size = UDim2.fromScale(0.35, 0.78),\n})\ncardArt.Parent = cardPopup\nlocal cardActor = Art.actor(cardArt, 1.12)\nlocal cardText = make')
b=change(b,'cardText.Text = table.concat',`local pyre = defId == "Pyre" and cardActor ~= nil
    cardArt.Visible = pyre
    cardPopup.Size = if pyre then UDim2.fromScale(0.7, 0.64) else UDim2.fromScale(0.4, 0.5)
    cardPopup.Position = if pyre then UDim2.fromScale(0.15, 0.18) else UDim2.fromScale(0.3, 0.2)
    cardText.Position = UDim2.fromScale(if pyre then 0.36 else 0.05, 0.04)
    cardText.Size = UDim2.fromScale(if pyre then 0.6 else 0.9, 0.82)
    cardText.Text = table.concat`)
b=change(b,'local function playEvents(events: { any })','local function playEvents(events: { any })')
b=change(b,'local source: string? = nil','local source: string? = nil')
b=change(b,'local actor = nil','local actor: any = nil')
b=change(b,'if icon then dot.BackgroundColor3 = Color3.fromRGB(106,47,56) end',`if icon then
                        dot.BackgroundColor3 = if awaitingUnit == u.id then Color3.fromRGB(132, 55, 56) else COLORS.panel
                    end`)
b=change(b,'\t\t\tchip.Parent = turnStrip',`            if u.defId == "Pyre" and Art.ready then
                chip.Text = ""
                Art.icon(chip, 0, 1)
            end
            chip.Parent = turnStrip`)
write('BattleUI.client',b)
let hub=read('baseline/client/HubUI.client.luau')
hub=change(hub,'local COLORS = UIKit.COLORS',`local Art = require(script.Parent:WaitForChild("PyreArt"))
local showPyre = require(script.Parent:WaitForChild("PyreShowcase"))
local COLORS = UIKit.COLORS`)
hub=change(hub,'local function panel(): Frame',`local function openPyre()
    if inBattle or gui:FindFirstChild("PyreShowcase") then
        return
    end
    showPyre(gui, HeroData.Pyre)
end

local function panel(): Frame`)
hub=change(hub,'fightButton.Parent = campaignPanel',`fightButton.Parent = campaignPanel

-- Let artists review the animations in Studio even on a fresh test profile.
if game:GetService("RunService"):IsStudio() and Art.ready then
    local preview = button({
        Name = "PreviewPyre", Text = "Pyre", ZIndex = 6, MaxText = 18,
        Position = UDim2.fromScale(0.595, 0.8), Size = UDim2.fromScale(0.07, 0.15),
        BackgroundColor3 = Color3.fromRGB(104, 43, 51),
    })
    preview.Parent = campaignPanel
    preview.Activated:Connect(openPyre)
end`)
hub=change(hub,'heroText.Parent = unitsPanel',`heroText.Parent = unitsPanel
local artButton = button({
    Name = "PyreDetails", Visible = false, Text = "", ZIndex = 7,
    BackgroundColor3 = COLORS.bg, Position = UDim2.fromScale(0.47, 0.13),
    Size = UDim2.fromScale(0.16, 0.5),
})
artButton.Parent = unitsPanel
local artStage = make("Frame", { Size = UDim2.fromScale(1, 0.81), BackgroundTransparency = 1 })
artStage.Parent = artButton
Art.actor(artStage, 1.12)
label({Text = "Preview", MaxText = 15, TextColor3 = COLORS.ready, Position = UDim2.fromScale(0, 0.8), Size = UDim2.fromScale(1, 0.16)}).Parent = artButton
artButton.Activated:Connect(openPyre)`)
hub=change(hub,'local h = if selectedHero then heroView(selectedHero) else nil',`local h = if selectedHero then heroView(selectedHero) else nil
    local showArt = h ~= nil and h.id == "Pyre" and Art.ready
    artButton.Visible = showArt
    heroText.Position = UDim2.fromScale(if showArt then 0.645 else 0.47, 0.13)
    heroText.Size = UDim2.fromScale(if showArt then 0.335 else 0.51, 0.5)`)
for(let id of ['h','r']){
hub=change(hub,'\t\ttextBlock({\n\t\t\tSize = UDim2.fromScale(1, 1),\n\t\t\tTextXAlignment = Enum.TextXAlignment.Center,',`        local withPortrait = ${id}.id == "Pyre" and Art.ready
        if withPortrait then
            local portrait = make("Frame", {
                Size = UDim2.fromScale(1, 0.44), BackgroundTransparency = 1, ZIndex = 8,
            })
            portrait.Parent = tile
            Art.icon(portrait, 0)
        end
        textBlock({
            Position = UDim2.fromScale(0, if withPortrait then 0.44 else 0),
            Size = UDim2.fromScale(1, if withPortrait then 0.55 else 1),
            TextXAlignment = Enum.TextXAlignment.Center,`)}
hub=change(hub,'inBattle = true\n',`inBattle = true
        local preview = gui:FindFirstChild("PyreShowcase")
        if preview then preview:Destroy() end
`)
write('HubUI.client',hub)
let gallery=read('studio/src/client/PyreShowcase.luau')
gallery=change(gallery,'return function(root,hero,start)','return function(root,hero)')
gallery=change(gallery,'local function layout()',`local function layout()`)
gallery=change(gallery,'root:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)','local resize = root:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)\n    pane.Destroying:Once(function() resize:Disconnect() end)')
gallery=gallery.slice(0,gallery.indexOf('    local function fight(id)'))+`    local close = btn(right, 0, .88, 1, .11, "Back", berry)
    close.Activated:Connect(function()
        pane:Destroy()
    end)
    return pane
end
`
gallery=change(gallery,'local function play(clip)','local function play(clip)')
write('PyreShowcase',gallery)
let art=read('studio/src/client/PyreArt/init.luau')
art=change(art,'-- Local preview. Shared full-resolution textures, no upload, networking or asset IDs.','-- Client-side Pyre textures shared by the battle and collection screens.')
art=change(art,'time += dt * speed',`if not parent.Visible or (parent.Parent and parent.Parent:IsA("GuiObject") and not parent.Parent.Visible) then
            return
        end
        time += dt * speed`)
art=change(art,'local view = image(parent, frames.Idle','local view = image(parent, frames.Idle')
write('PyreArt/init',art)


const fs=require('fs'),p=require('path'),art=process.argv[2],catalog=p.join(art,'Models and Textures.md'),d=p.join(art,'../08 Decisions'),log=p.join(d,'Decision Log.md'),entry=p.join(d,'D-098 Warden v2.md')
const read=f=>fs.readFileSync(f,'utf8')
const md=read(catalog),s=read(log),section=read('catalog-section.md').replace(/^\uFEFF/,'').trimEnd()
const a=md.indexOf('### Warden v2 · Draft'),b=md.indexOf('### Warden v1 · Current playable version')
const match=s.match(/^\| D-097 .*$/m)
if(a<0||b<a||!match||s.includes('D-098')||fs.existsSync(entry))throw Error('Review latest decision log or catalog')
let n=0
for(let [,link] of section.matchAll(/\]\((Assets\/[^)]+)\)/g)){
 if(!fs.existsSync(p.join(art,decodeURIComponent(link))))throw Error(link)
 n++
}
const note=`---
type: decision
id: D-098
status: approved
date: 2026-12-15
tags: [decision, art]
---
# D-098 Warden v2

## Decision

Earl approved the [[Models and Textures#Warden|Warden v2 design]] following the Pyre redesign. The new illustration is Warden’s current visual reference under [[D-095 Guard Art Standard]].

## Implementation

The layered rig keeps Warden’s torso still at idle, attaches the rune shield to the grip and uses a bent arm for Taunt. The bash, Taunt and Bulwark each have their own motion and effect. Both versions and their source files remain available in the shared art inventory. See [[Unit Art Workflow]].
`
const line='| D-098 | 2026-12-15 | Earl approved Warden v2 in the style of Guard and Pyre v2. | [[D-098 Warden v2]] |'
const eol=x=>x.includes('\r\n')?'\r\n':'\n'
if(read(catalog)!==md||read(log)!==s)throw Error('Concurrent edit')
fs.writeFileSync(entry,note,{flag:'wx'})
fs.writeFileSync(log,s.replace(match[0],match[0]+eol(s)+line))
fs.writeFileSync(catalog,md.slice(0,a)+section.replace(/\r?\n/g,eol(md))+md.slice(b+'### Warden v1 · Current playable version'.length))
console.log(n,'asset links verified',read(log).includes(line),read(catalog).includes('### Warden v2 · Approved'))


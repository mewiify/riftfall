const fs=require('fs'),p=require('path'),art=process.argv[2],catalog=p.join(art,'Models and Textures.md'),d=p.join(art,'../08 Decisions'),log=p.join(d,'Decision Log.md'),entry=p.join(d,'D-100 Stoker v3.md')
const read=f=>fs.readFileSync(f,'utf8')
const md=read(catalog),s=read(log),section=read('catalog-section.md').replace(/^\uFEFF/,'').trimEnd()
const a=md.indexOf('### Stoker v3 · Draft'),b=md.indexOf('### Stoker v2 · Current playable version')
const match=s.match(/^\| D-099 .*$/m)
if(a<0||b<a||!match||s.includes('D-100')||fs.existsSync(entry))throw Error('Review latest decision log or catalog')
let n=0
for(let [,link] of section.matchAll(/\]\((Assets\/[^)]+)\)/g)){
 if(!fs.existsSync(p.join(art,decodeURIComponent(link))))throw Error(link)
 n++
}
const note=`---
type: decision
id: D-100
status: approved
date: 2026-12-15
tags: [decision, art]
---
# D-100 Stoker v3

## Decision

Earl approved the [[Models and Textures#Stoker|Stoker v3 design]] following the Pyre, Warden and Tracker redesigns. The new illustration is Stoker’s current visual reference under [[D-095 Guard Art Standard]].

## Implementation

The layered furnace, shovel and flame follow Stoker’s movements. The regular coal toss and empowered fireball use the existing combat results. The earlier versions and their source files remain available in the shared art inventory. See [[Unit Art Workflow]].
`
const line='| D-100 | 2026-12-15 | Earl approved Stoker v3 under the Guard quality standard. | [[D-100 Stoker v3]] |'
const eol=x=>x.includes('\r\n')?'\r\n':'\n'
if(read(catalog)!==md||read(log)!==s)throw Error('Concurrent edit')
fs.writeFileSync(entry,note,{flag:'wx'})
fs.writeFileSync(log,s.replace(match[0],match[0]+eol(s)+line))
fs.writeFileSync(catalog,md.slice(0,a)+section.replace(/\r?\n/g,eol(md))+md.slice(b+'### Stoker v2 · Current playable version'.length))
console.log(n,'asset links verified',read(log).includes(line),read(catalog).includes('### Stoker v3 · Approved'))






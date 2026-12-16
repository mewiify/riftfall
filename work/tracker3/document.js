const fs=require('fs'),p=require('path'),art=process.argv[2],catalog=p.join(art,'Models and Textures.md'),d=p.join(art,'../08 Decisions'),log=p.join(d,'Decision Log.md'),entry=p.join(d,'D-099 Tracker v3.md')
const read=f=>fs.readFileSync(f,'utf8')
const md=read(catalog),s=read(log),section=read('catalog-section.md').replace(/^\uFEFF/,'').trimEnd()
const a=md.indexOf('### Tracker v3 · Draft'),b=md.indexOf('### Tracker v2 · Current playable version')
const match=s.match(/^\| D-098 .*$/m)
if(a<0||b<a||!match||s.includes('D-099')||fs.existsSync(entry))throw Error('Review latest decision log or catalog')
let n=0
for(let [,link] of section.matchAll(/\]\((Assets\/[^)]+)\)/g)){
 if(!fs.existsSync(p.join(art,decodeURIComponent(link))))throw Error(link)
 n++
}
const note=`---
type: decision
id: D-099
status: approved
date: 2026-12-15
tags: [decision, art]
---
# D-099 Tracker v3

## Decision

Earl approved the [[Models and Textures#Tracker|Tracker v3 design]] following the Pyre and Warden redesigns. The new illustration is Tracker’s current visual reference under [[D-095 Guard Art Standard]].

## Implementation

The frog hood follows the face and the flute rests between the fingers and palm. Dew Shot and Volley use different casting hands and effects. The earlier versions and their source files remain available in the shared art inventory. See [[Unit Art Workflow]].
`
const line='| D-099 | 2026-12-15 | Earl approved Tracker v3 in the style of Guard, Pyre v2 and Warden v2. | [[D-099 Tracker v3]] |'
const eol=x=>x.includes('\r\n')?'\r\n':'\n'
if(read(catalog)!==md||read(log)!==s)throw Error('Concurrent edit')
fs.writeFileSync(entry,note,{flag:'wx'})
fs.writeFileSync(log,s.replace(match[0],match[0]+eol(s)+line))
fs.writeFileSync(catalog,md.slice(0,a)+section.replace(/\r?\n/g,eol(md))+md.slice(b+'### Tracker v2 · Current playable version'.length))
console.log(n,'asset links verified',read(log).includes(line),read(catalog).includes('### Tracker v3 · Approved'))




const fs=require('fs'),z=require('zlib'),sharp=require('sharp'),assert=require('assert')
const xml=fs.readFileSync('../outputs/Riftfall-Pyre.rbxlx','utf8')
async function check(){
for(let name of ['BattleUI','PyreShowcase','Practice','HeroData','BattleEngine','PyreArt','FightData','UIKit'])assert(xml.includes('<string name="Name">'+name+'</string>'))
for(let name of ['PlayerData','ProfileStore','HubService','DataStoreService'])assert(!xml.includes(name))
for(let key of ['Idle','Attack','Ability','Hit','Icons']){
let chunks=[],r=new RegExp('<string name="Name">'+key+'([0-9]+)</string>\\s*<string name="Source"><!\\[CDATA\\[return "([a-zA-Z0-9+/=]+)"','g')
for(let match of xml.matchAll(r))chunks[Number(match[1])-1]=match[2]
const raw=z.zstdDecompressSync(Buffer.from(chunks.join(''),'base64'))
assert.equal(raw.length,key==='Icons'?1048576:4194304)
if(key!=='Icons')assert(raw.equals(await sharp('pack/Animation/'+key+'.png').ensureAlpha().raw().toBuffer()))
console.log(key,chunks.length,raw.length)
}}
check()

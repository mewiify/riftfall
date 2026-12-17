// Run node art/UnitPortraits/Compose.cjs with Node 24, sharp, @napi-rs/canvas and pngjs.
// Add a transparent <HeroId>.png and a matching focus in Focus.json, in master pixels.
// [tileX,tileEyeY,tileScale,cardX,cardEyeY,cardScale,revealX,revealScale] optionally followed by tile, card, reveal eye lines.
// Reveal shares cardEyeY. The UI renders names and status above the artwork.
const fs=require('node:fs'),path=require('node:path'),sharp=require('sharp')
const {createCanvas,loadImage}=require('@napi-rs/canvas')
const art=path.resolve(__dirname,'..')
const client=path.resolve(art,'../src/client')
const focus=require('./Focus.json')
const heroes=Object.keys(focus)
const colors={Common:'#c4d6f4',Rare:'#80e2f8',Epic:'#d3a4ff',Legendary:'#ffdd7e',Mythic:'#ff9eaa'}
const tiers=new Map()
const data=fs.readFileSync(path.resolve(art,'../src/shared/Combat/HeroData.luau'),'utf8')
for(const [,id,tier] of data.matchAll(/^\s*(\w+)\s*=\s*hero\(\s*"[^"]+",\s*"(\w+)"/gm)) tiers.set(id,tier)
for(const [,id,tier] of data.matchAll(/^\s*(\w+)\s*=\s*\{\s*id\s*=\s*"[^"]+",\s*name\s*=\s*"[^"]+",\s*rarity\s*=\s*"(\w+)"/gm)) tiers.set(id,tier)
for(const id of tiers.keys()){
 if(!focus[id] && (fs.existsSync(path.join(client,id+'Art')) || fs.existsSync(path.join(__dirname,id+'.png'))))
  throw Error(id+' needs a portrait and Focus.json entry before shipping')
}
for(const file of fs.readdirSync(__dirname).filter(f=>f.endsWith('.png'))){
 if(!focus[file.slice(0,-4)]) throw Error('Missing focus for '+file)
}
const layouts={
 Tile:{base:'Token',size:[144,156],mask:[[8,17],[17,8],[127,8],[136,17],[136,139],[127,148],[17,148],[8,139]],fade:[[0,0],[.55,0],[.75,.73],[.91,.97],[1,1]]},
 Card:{base:'Blank',size:[256,522],mask:[[6,16],[16,6],[116,6],[128,13],[140,6],[240,6],[250,16],[250,467],[240,477],[128,512],[16,477],[6,467]],fade:[[0,0],[.42,0],[.60,.18],[.72,.78],[.88,.96],[1,1]]},
 Reveal:{base:'Base',size:[160,505],mask:[[6,16],[16,6],[144,6],[154,16],[154,480],[146,489],[80,499],[14,489],[6,480]],fade:[[0,.55],[.15,0],[.53,0],[.78,.77],[.89,.97],[1,1]]}
}
async function cropBG(n){
 const dir=n.startsWith('Base')?'Summon':'Hub'
 const [file,left,top,width,height]=JSON.parse(fs.readFileSync(path.join(art,dir,'Rectangles.json')))[n]
 return await loadImage(await sharp(path.join(art,dir,file+'.png')).extract({left,top,width,height}).png().toBuffer())
}

async function main(){
 const placements={Hub:{},Summon:{}}
 const pages=new Map()
 for(const id of heroes){
  const tier=tiers.get(id)
  const f=focus[id]
  if(!colors[tier] || ![8,11].includes(f.length) || !f.every(v=>Number.isFinite(v)&&v>0))throw Error('Check tier and focus for '+id)
  const [x,y,z,a,b,d,e,g,ty=84,cy=213,ry=207]=f
  const aim={Tile:[x,y,ty,z],Card:[a,b,cy,d],Reveal:[e,b,ry,g]}
  const img=await loadImage(path.join(__dirname,id+'.png'))
  for(const [key,l] of Object.entries(layouts)){
   const [w,h]=l.size,bg=await cropBG(l.base+tier)
   let c=createCanvas(w*3,h*3),ctx=c.getContext('2d')
   ctx.scale(3,3);ctx.imageSmoothingQuality='high';ctx.drawImage(bg,0,0,w,h)
   ctx.save();ctx.beginPath();for(let [x,y] of l.mask)ctx.lineTo(x,y);ctx.closePath();ctx.clip()
   const [cx,cy,eyeY,s]=aim[key]
   if(cx>=img.width||cy>=img.height)throw Error('Focus outside '+id)
   ctx.drawImage(img,w/2-cx*s,eyeY-cy*s,img.width*s,img.height*s)
   let g=ctx.createLinearGradient(0,0,0,h)
   for(let [p,a] of l.fade)g.addColorStop(p,'rgba(6,12,34,'+a+')')
   ctx.fillStyle=g;ctx.fillRect(0,0,w,h);ctx.restore()
   ctx.lineWidth=key==='Card'?2:1.3;ctx.strokeStyle=colors[tier];ctx.stroke()

   const dir=key==='Reveal'?'Summon':'Hub'
   const cap=dir==='Hub'?4:6
   const index=heroes.indexOf(id), page=Math.floor(index/cap)
   const name='Spotlight'+(page?'P'+page+'_':'')
   const left=w*(index%cap),top=key==='Tile'?522:0
   placements[dir][key+id]=[name,left,top,w,h]
   const file=path.join(art,dir,name+'.png')
   if(!pages.has(file)) pages.set(file,{width:0,height:0,cells:[]})
   const p=pages.get(file)
   p.width=Math.max(p.width,left+w);p.height=Math.max(p.height,top+h)
   p.cells.push({input:await sharp(c.toBuffer('image/png')).resize(w,h).png().toBuffer(),left,top})
  }
 }
 for(const [file,{width,height,cells}] of pages){
  await sharp({create:{width,height,channels:4,background:'#00000000'}}).composite(cells).png().toFile(file)
 }
 for(const [dir,rects] of Object.entries(placements)){
  const file=path.join(art,dir,'Rectangles.json')
  const meta=JSON.parse(fs.readFileSync(file))
  for(const [key,[sheet]] of Object.entries(meta)){
   if(sheet.startsWith('Spotlight') || (sheet==='Pulls' && key.startsWith('Hero')) || key==='PyreHero')delete meta[key]
  }
  fs.writeFileSync(file,JSON.stringify({...meta,...rects},null,2)+'\n')
  require(path.join(art,dir,'Pack.cjs'))
 }
 console.log(heroes.length+' portraits for '+tiers.size+' heroes')
}
main().catch(e=>{console.error(e);process.exitCode=1})


// Run with Node 24 and pngjs installed. Sources are the adjacent PNG sheets.
const fs=require('node:fs'),path=require('node:path'),z=require('node:zlib'),{PNG}=require('pngjs')
const out=path.resolve(__dirname,'../../src/client/SummonResults')
fs.mkdirSync(out,{recursive:true})
const lua=(k,s)=>fs.writeFileSync(path.join(out,k+'.luau'),s+'\n')
const rects=require('./Rectangles.json'), q=JSON.stringify
let index='return {\n    Sheets = {\n'
for (const key of ['Valley','Pulls',...new Set(Object.values(rects).map(r=>r[0]).filter(s=>s.startsWith('Spotlight')))]){
  const {width,height,data}=PNG.sync.read(fs.readFileSync(path.join(__dirname,key+'.png')))
  const packed=z.zstdCompressSync(data,{params:{[z.constants.ZSTD_c_compressionLevel]:15,[z.constants.ZSTD_c_contentSizeFlag]:1}})
  if(!z.zstdDecompressSync(packed).equals(data))throw Error(key)
  const chunks=packed.toString('base64').match(/.{1,119000}/g)
  chunks.forEach((piece,i)=>lua(key+(i+1),'return '+q(piece)))
  index+='        '+key+' = {'+[width,height,chunks.length].join(', ')+'},\n'
  for(const [id,[sheet,x,y,w,h]] of Object.entries(rects))if(sheet===key && (x<0||x+w>width||y<0||y+h>height))throw Error(id)
  console.log(key,chunks.length,packed.length)
}
index+='    },\n    Rects = {\n'
for(const [key,box] of Object.entries(rects))index+='        '+key+' = {'+box.map(v=>q(v)).join(', ')+'},\n'
lua('SheetIndex',index+'    },\n}')

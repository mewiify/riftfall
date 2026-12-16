// Run with Node 24 and sharp to rebuild the embedded Roblox backgrounds.
const fs = require('node:fs');
const path = require('node:path');
const z = require('node:zlib');
const sharp = require('sharp');
const dest = path.resolve(__dirname, '../../src/client/Battlefields');
const files = fs.readdirSync(__dirname).filter(n => /^\d\d_.*\.png$/.test(n)).sort();
async function pack(){
  fs.mkdirSync(dest,{recursive:true});
  const rows = [];
  if (files.length !== 5) throw Error("Expected five chapter masters");
  for (const [i, file] of files.entries()){
    const id = i+1;
    if(parseInt(file,10)!==id) throw Error("Invalid chapter number: "+file);
    const name = file.slice(3,-4).replaceAll('_',' ');
    const img = sharp(path.join(__dirname,file));
    const {width,height}=await img.metadata();
    const raw = await img.resize(1024,576,{fit:'cover'}).ensureAlpha().raw().toBuffer();
    const packed = z.zstdCompressSync(raw,{params:{[z.constants.ZSTD_c_compressionLevel]:14,[z.constants.ZSTD_c_contentSizeFlag]:1}});
    if(raw.length!==1024*576*4 || !raw.equals(z.zstdDecompressSync(packed)))throw Error("Bad encoding");
    const chunks = packed.toString('base64').match(/.{1,119000}/g);
    console.log(name,width,height,chunks.length,packed.length);
    chunks.forEach((chunk,j)=>fs.writeFileSync(path.join(dest,'C'+id+'_'+(j+1)+'.luau'),'return "'+chunk+'"\n'));
    rows.push('    {name = "' + name + '", parts = ' + chunks.length + '},');
  }
  fs.writeFileSync(path.join(dest,'Index.luau'),'return {\n'+rows.join('\n')+'\n}\n');
}
pack().catch(e=>{console.error(e);process.exitCode=1});

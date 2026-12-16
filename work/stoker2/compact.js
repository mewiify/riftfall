const fs=require('fs')
function patch(n,fn){fs.writeFileSync(n,fn(fs.readFileSync(n,'utf8')))}
patch('StokerArt/init.luau',s=>s.replaceAll("256","128").replace('decode("Icons", 512)','decode("Icons", 256)').replace('if not ok then warn','if not ok then\n\tfor _, object in textures do object:Destroy() end\n\ttable.clear(textures)\n\twarn').replace(', parts) end',', parts)\nend'))
patch("icons.js",s=>s.replaceAll("256","128").replaceAll("512","256").replaceAll('250','122').replace("let chunks=z.zstdCompressSync(data).toString('base64').match(/.{1,125000}/g)","let encoded=z.zstdCompressSync(data).toString('base64')\nconst chunkSize=Math.ceil(encoded.length/3)\nconst chunks=[0,1,2].map(i=>encoded.slice(i*chunkSize,(i+1)*chunkSize))"))


const fs=require('fs'),dir="integration/src/client/PyreArt/"
let art=fs.readFileSync(dir+'init.luau','utf8')
art=art.slice(0,art.indexOf('local clips ='))+fs.readFileSync('rigPlayer.txt','utf8')+'\n'+art.slice(art.indexOf('function Art.cast'))
art=art.slice(0,art.indexOf('local ok, frames'))+`local ok, parts, icons = pcall(function()
    return decode("Parts", 1024), decode("Icons", 512)
end)
`+art.slice(art.indexOf('Art.ready = ok'))
art=art.replace('controls. ", frames','controls. ", parts').replace(/^ +/gm,a=>'\t'.repeat(a.length/4))
fs.writeFileSync(dir+'init.luau',art)
for(let f of fs.readdirSync(dir).filter(n=>/^(Idle|Attack|Ability|Hit)\d+\.luau$/.test(n)))fs.renameSync(dir+f,'initialAtlas/'+f)


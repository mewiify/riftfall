const fs=require("fs"),p=require("path"),assert=require('assert'),live=process.argv[2],art=p.join(live,"SniperArt")
const files=fs.readdirSync('before')
assert(!fs.existsSync(art))
function check(n){assert(fs.readFileSync(p.join(live,n)).equals(fs.readFileSync('before/'+n)),n+' concurrent edit')}
for(let n of files)check(n)
fs.cpSync('SniperArt',art,{recursive:true,errorOnExist:true,force:false})
for(let n of files){check(n);fs.copyFileSync(n,p.join(live,n))}
for(let n of [...files,...fs.readdirSync(art).map(n=>'SniperArt/'+n)])assert(fs.readFileSync(n).equals(fs.readFileSync(p.join(live,n))))
console.log('Wrote and verified 15 Sniper modules and three UI files')

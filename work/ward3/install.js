const fs=require("fs"),path=require("path"),assert=require("assert")
const live=path.join(process.argv[2],"WardenArt"),archive=path.join(process.argv[3],"Assets/Warden/Archive/v2-live-2026-12-15")
const old="original/WardenArt",next="WardenArt"
const files=p=>fs.readdirSync(p).sort()
const same=(p,q)=>{assert.deepStrictEqual(files(p),files(q));for(const n of files(p))assert(fs.readFileSync(path.join(p,n)).equals(fs.readFileSync(path.join(q,n))),n)}
same(old,live)
assert.deepStrictEqual(files(old),files(next))
assert(!fs.existsSync(archive))
fs.cpSync("original",archive,{recursive:true})
same(old,path.join(archive,"WardenArt"))
for(let n of files(next))fs.copyFileSync(path.join(next,n),path.join(live,n))
same(next,live)
console.log("Verified",files(live).length,"modules and previous version backup")


const sharp=require("sharp"),a=process.argv[2]+"/Assets/",o="outputs/"
async function page(name,files,cols,w,h){
let layers=[]
for(let [i,src] of files.entries())layers.push({left:i%cols*w,top:Math.floor(i/cols)*h,input:await sharp(src).resize(w,h,{fit:"contain",background:"#00000000"}).png().toBuffer()})
await sharp({create:{width:cols*w,height:Math.ceil(files.length/cols)*h,channels:4,background:"#efe7f1"}}).composite(layers).toFile("work/tracker3/"+name+".png")
}
(async()=>{
await page('study',[a+"Pyre/References/01-pyre-current-design.png",...[1,2,3,4,5,6].map(i=>a+"Pyre/References/style-reference-"+i+".png"),o+"Pyre.png",o+"Pyre-Motion.webp",o+"Guard-Rig.png",o+"Guard-Sheet.png",o+"Guard-Battle.jpg",o+"Guard-Motion.webp",o+"Tracker-Sheet.png",a+"Tracker Dart Frog/Rig/Assembled.png"],3,315,190)
for(let [name,file] of Object.entries({old:'Tracker-Dart-Frog-v2',guard:'Guard-v1',pyre:'Pyre-v2',warden:'Warden-v2'}))await page(name,[o+file+'.png'],1,430,515)
})()

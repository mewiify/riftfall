const {createCanvas,loadImage,GlobalFonts}=require('@napi-rs/canvas'),fs=require('fs')
for(let [name,file] of Object.entries({Display:'georgiab',Sans:'segoeuib'}))GlobalFonts.registerFromPath('C:/Windows/Fonts/'+file+'.ttf',name)
async function main(){
const canvas=createCanvas(1600,1060),g=canvas.getContext('2d')
g.fillStyle='#201a2b';g.fillRect(0,0,1600,1060)
g.fillStyle='#2b2339';g.fillRect(0,0,1216,1060)
const text=(s,x,y,font,col)=>{g.fillStyle=col;g.font=font;g.textAlign='center';g.fillText(s,x,y)}
const gold='#e7bb83',cream='#fff2df'
g.letterSpacing='4px';text('RIFTFALL    /    CHARACTER REVIEW',608,62,'21px Sans',gold)
g.fillStyle='#7e635e';g.fillRect(54,53,286,2);g.fillRect(877,53,286,2)
g.letterSpacing='0px'
for(let [i,file] of process.argv.slice(2).entries()){
const img=await loadImage(file), x=i?875:284
let [l,t,r,b]=i?[0,8,img.width,1346]:[0,10,img.width,1405]
function place(cx,base,h){const w=img.width*h/(b-t);g.drawImage(img,cx-w/2,base-b*h/(b-t),w,img.height*h/(b-t))}
place(x,870,710)
text(i?'Pyre':'Guard',x,980,'54px Display',cream)
text(i?'Fire mage   /   Draft 02':'Frontline   /   Reference',x,1021,'21px Sans',gold)
place(i?1487:1327,817,125)
place(i?1487:1327,552,79)
place(i?1487:1327,311,56)
}
text('Battle scale',1408,131,'38px Display',cream)
for(let [y,n] of [[361,56],[604,79],[871,125]])text(n+' px',1408,y,'22px Sans',gold)
fs.writeFileSync('../../outputs/Pyre-and-Guard.png',canvas.toBuffer('image/png'))
require('sharp')('../../outputs/Pyre-and-Guard.png').resize(980).toFile('pair.png')
}
main()


const {createCanvas,loadImage,GlobalFonts}=require('@napi-rs/canvas'),fs=require('fs')
for(let [name,file] of Object.entries({Display:'georgiab',Sans:'segoeuib'}))GlobalFonts.registerFromPath('C:/Windows/Fonts/'+file+'.ttf',name)
async function main(){
const c=createCanvas(1872,1110),g=c.getContext('2d')
g.fillStyle='#251f2e';g.fillRect(0,0,c.width,c.height);g.fillStyle='#30293b';g.fillRect(624,0,624,968)
const text=(s,x,y,font,col)=>{g.fillStyle=col;g.font=font;g.textAlign='center';g.fillText(s,x,y)}
const gold='#e8bf91',cream='#fff0dc'
g.letterSpacing='6px';text('RIFTFALL    /    WARDEN    /    DESIGN 02',936,68,'24px Sans',gold)
g.fillStyle='#826558';g.fillRect(55,59,497,2);g.fillRect(1320,59,497,2)
g.letterSpacing='0px'
for(let [i,name] of ['Guard-v1','Warden-v2','Pyre-v2'].entries()){
const img=await loadImage('../../outputs/'+name+'.png'), x=312+624*i
let [t,b]=[[11,1403],[13,1354],[14,1342]][i]
function place(cx,base,h){const w=img.width*h/(b-t);g.drawImage(img,cx-w/2,base-b*h/(b-t),w,img.height*h/(b-t))}
place(x,793,668)
text(name.split('-')[0],x,883,'54px Display',cream)
text(['Frontline','Guardian','Fire mage'][i],x,927,'22px Sans',gold)
}
g.fillStyle='#212a2c';g.fillRect(0,968,1872,142)
for(let [k,h] of [56,80,110].entries()){
let x=k*624
text(h+' px',x+111,1047,'22px Sans',gold)
for(let [i,name] of ['Guard-v1','Warden-v2','Pyre-v2'].entries()){
let [t,b]=[[11,1403],[13,1354],[14,1342]][i],img=await loadImage('../../outputs/'+name+'.png')
let w=img.width*h/(b-t);g.drawImage(img,x+237+132*i-w/2,1040+h/2-b*h/(b-t),w,img.height*h/(b-t))
}}
fs.writeFileSync('../../outputs/Warden-v2-Comparison.png',c.toBuffer('image/png'))
await require('sharp')('../../outputs/Warden-v2-Comparison.png').resize(1050).toFile('check.png')
}
main()

// Run with Node 24 and pngjs from any directory. Rebuilds the seven motion clips and their runtime payload.
const fs = require('node:fs')
const path = require('node:path')
const z = require('node:zlib')
const {PNG} = require('pngjs')
const dir = __dirname + '/'
const src = path.resolve(dir,'../../../../src/client/ShortlistArt') + '/'
const regions = {
  "Head": [4, 4, 184, 157],
  "Blink": [196, 4, 184, 157],
  "Sing": [388, 4, 184, 157],
  "Hit": [580, 4, 184, 157],
  "Dress": [4, 169, 289, 261],
  "Locks": [301, 169, 237, 257],
  "Baton": [546, 169, 212, 244],
  "Palm": [4, 439, 208, 166],
  "Harp": [220, 438, 158, 185],
  "Flute": [386, 438, 137, 159],
  "Face": [535, 423, 201, 201],
  "skillRallyTeamAtStart": [4, 634, 122, 122],
  "skillCrescendo": [134, 634, 122, 122],
  "skillEncore": [264, 634, 122, 122],
  "Ember": [394, 634, 122, 122],
  "Ripple": [529, 634, 112, 112],
  "Flash": [650, 634, 112, 112]
}
function pack(folder, prefix, image) {
    const bytes = image.data || image
    const packed = z.zstdCompressSync(bytes, {params:{[z.constants.ZSTD_c_compressionLevel]:15,[z.constants.ZSTD_c_contentSizeFlag]:1}})
    if (!z.zstdDecompressSync(packed).equals(bytes)) throw Error(prefix)
    const parts = packed.toString('base64').match(/.{1,119000}/g)
    fs.mkdirSync(folder, {recursive:true})
    parts.forEach((v,i) => fs.writeFileSync(path.join(folder,prefix+(i+1)+'.luau'), 'return "'+v+'"\n'))
    return parts.length
}
const frames={},cues={Idle:-1,Attack:10,Hit:3,Victory:-1,RallyTeamAtStart:14,Crescendo:17,Encore:19},launch={}
function smooth(i,a,b){let t=Math.max(0,Math.min(1,(i-a)/(b-a)));return t*t*(3-2*t)}
let round=v=>Math.round(v*10)/10

// Each frame is an ordered list of atlas regions, center points, sizes, angles and opacities.
for(let [key,n] of Object.entries({Idle:48,Attack:30,RallyTeamAtStart:32,Crescendo:42,Encore:44,Hit:12,Victory:34})){
    let seq=frames[key]=[],cue=cues[key],idle=key==='Idle',victory=key==='Victory',strike=key==='Attack',hit=key==='Hit',cres=key==='Crescendo',enc=key==='Encore',rally=key==='RallyTeamAtStart'
    for(let i=0;i<n;i++){
        let row=[],t=i/(n-1),phase=i*2*Math.PI/n,w=idle?1:Math.sin(t*Math.PI)
        function seg(a,b,c,d){return smooth(i,a,b)*(1-smooth(i,c,d))}
        // Rotate the sprite around its normalized pivot. Return the transformed position of a point on the sprite.
        function part(k, x, y, W, H, r=0, op=1, u=.5, v=.5) {
            const a = r * Math.PI / 180
            function point(U,V) {
                const dx=(U-u)*W, dy=(V-v)*H
                return [round(x+Math.cos(a)*dx-Math.sin(a)*dy), round(y+Math.sin(a)*dx+Math.cos(a)*dy)]
            }
            row.push([k, ...point(.5,.5), round(W), round(H), round(r), Math.round(op*100)/100])
            return point
        }

        let inhale=(1-Math.cos(phase))*.5*w,swing=Math.sin(phase)*w,prep=cue>4?seg(0,cue-7,cue-6,cue-2):0,
        beat=cue>4?seg(cue-6,cue-3,cue-1,cue+8):0,echo=enc?seg(20,24,26,35):0,
        lift=(cres||rally)?seg(1,cue-5,cue+1,n-2):victory?seg(0,9,22,32):0,ouch=hit?seg(0,3,4,11):0
        let sway=2*swing-3*prep+6*beat-7*ouch+2*echo,dy=-3*inhale-4*lift+3*beat+4*ouch
        let fire=cue-3,x=177+sway,y=133+dy,tilt=1.25*swing+2*prep-3*beat+4*ouch-echo*3
        let hX=43+4*swing-6*lift+5*beat+6*ouch,hY=78+7*(Math.cos(phase)-1)*w-15*lift+12*beat+18*ouch,
        fX=328+4*inhale+4*beat+3*lift+3*ouch,fY=126+7*swing-41*lift-55*beat*(1-lift)+19*ouch
        if(cres){hY+=54*seg(0,8,9,16)-13*seg(11,17,23,37);fY+=39*seg(1,8,9,16)-31*seg(11,17,23,39)}
        if(rally){hY+=32*lift;fY+=81*lift}
        let orbit=enc?2*Math.PI*smooth(i,4,36):0
        if(enc){hX+=4*Math.sin(orbit);hY+=41*(1-Math.cos(orbit));fX-=3*Math.sin(orbit);fY-=9*(1-Math.cos(orbit))}
        let k=idle&&(i===32||i===33)||prep>.77||victory&&lift>.65?'Blink':ouch>.3?'Hit':(beat>.4||echo>.2||cres&&lift>.8)?'Sing':'Head'
        let wave=(cres?1.24:rally ? -0.6 : 1)*lift
        part('Locks',x-14,y-31,181,191,1.8*swing+5*lift+7*beat-6*ouch,1,.79,.19)
        part('Palm',x+25,y+38,101,83,-3*swing-18*wave-6*prep+9*beat+12*ouch-15*echo,1,.16,.65)
        part('Dress',180,335,236,207-dy,-sway*.26,1,.5,1)
        part(k,x-2,y+6,134,115,tilt-5*lift+6*beat-5*ouch,1,.62,.78)
        let angle=3*swing-9*prep-11*lift+(strike?48:cres?-10:rally?40:30)*beat+21*ouch+41*echo
        let pt=part('Baton',x+29,y+12,80,92,angle,1,.105,.73),tip=pt(.98,.02)
        part('Harp',hX,hY,78+lift*7,92+lift*8,-3*swing-12*beat+7*prep+9*ouch+9*echo)
        part('Flute',fX,fY,63,73,5*swing+7*lift-12*beat+8*ouch-12*echo)
        if(cue>4&&i===fire)launch[key]=[fire,...tip]
        if((cres||rally||enc)&&i>=cue-9&&i<=cue+8){let a=(i-cue+9)/17,b=Math.sin(Math.PI*a);part('Ripple',180,rally?297-a*19:263-a*90,140+220*a,43+82*a,0,b*.76)}
        if(cue>4&&i>=fire-3&&i<=fire+7){let pulse=Math.sin(Math.PI*(i-fire+3)/10);part('Flash',...tip,12+32*pulse,12+32*pulse,20*i,pulse)}
        if (!hit && !idle) {
            for (let j=0; j<(enc?2:cres?3:1); j++) {
                const d=i-(victory?9:cres?cue-10:cue-5)-j*(cres?5:8)
                if (d<0 || d>13) continue
                const u=d/13
                for (const side of [-1,1]) {
                    const xx=side===1?fX:hX, yy=side===1?fY:hY
                    part('Ember',xx-side*(12+50*u),yy+24-52*u,19,19,side*16*Math.sin(u*5),Math.sin(u*Math.PI))
                }
            }
        }
        seq.push(row)
    }
}
let clips=JSON.stringify({regions,frames,cues,launch})
fs.writeFileSync(dir+'Clips.json',clips+'\n')
let atlas=PNG.sync.read(fs.readFileSync(dir+'Atlas.png')),n=pack(src+'UConductor','Pixels',atlas)
if(pack(src+'UConductor','Clips',Buffer.from(clips))!==1)throw Error("clips")
let spec={id:"Conductor",dir:"UConductor",hero:true,keys:["RallyTeamAtStart","Crescendo","Encore"],chunks:n,enemy:false,color:"#f5cdeb",kind:"music",cues}

const file=src+'Index.luau'
const data=fs.readFileSync(file,'utf8')
const match=data.match(/\[==\[([\s\S]+?)\]==\]/)
if(!match) throw Error("Missing shortlist JSON")
const index=JSON.parse(match[1])
index.Conductor=spec
fs.writeFileSync(file,data.replace(match[1],JSON.stringify(index)))



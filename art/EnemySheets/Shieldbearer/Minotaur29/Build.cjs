// Run with Node 24, pngjs and sharp. The shared renderer consumes one 768px RGBA atlas at 24 fps.
const fs = require('node:fs')
const path = require('node:path')
const z = require('node:zlib')
const sharp = require('sharp')
const {PNG} = require('pngjs')
const dir = __dirname + '/'
const src = path.resolve(dir, '../../../../src/client/ShortlistArt')
const folder = 'UShieldbearer29'
const regions = {
    Head: [4,4,240,218], Roar: [252,4,240,218], Hurt: [500,4,240,218],
    Chest: [4,230,237,258], Fist: [249,230,188,242], Shield: [445,230,174,278],
    Face: [627,230,136,136], Flash: [627,374,128,128],
    Front: [4,516,204,192], Rear: [216,516,224,162], skillCover: [448,516,146,146],
    Ember: [602,516,128,128], Ripple: [602,652,112,112]
}
async function buildAtlas() {
    const layers = []
    const add = async (name, input, fit='fill') => {
        const [left,top,width,height] = regions[name]
        const png = await sharp(input).resize(width,height,{fit,background:'#00000000'}).png().toBuffer()
        layers.push({input:png,left,top})
    }
    // The main part sheet and expression sheet have different row boundaries.
    for (const [name,file,left,top,width,height] of [
        ['Head','Parts',0,0,624,608], ['Chest','Parts',624,0,630,608],
        ['Fist','Parts',0,608,624,646], ['Shield','Parts',624,608,630,646],
        ['Roar','Expressions',0,542,624,383], ['Hurt','Expressions',624,542,630,383],
        ['Front','Expressions',0,925,624,329], ['Rear','Expressions',624,925,630,329]
    ]) {
        const cell = await sharp(dir+file+'.png').extract({left,top,width,height}).png().toBuffer()
        const part = await sharp(cell).trim({threshold:10}).png().toBuffer()
        await add(name,part)
        if (name==='Shield') {
            const seal = await sharp(part).resize(196,238,{fit:'fill'}).extend({
                left:30,right:30,top:9,bottom:9,background:'#00000000'
            }).png().toBuffer()
            await add('skillCover',seal)
            fs.writeFileSync(dir+'Cover.png',seal)
        }
    }
    const face = await sharp(dir+'Master.png').extract({left:125,top:56,width:630,height:630}).resize(256).png().toBuffer()
    await add('Face',face)
    fs.writeFileSync(dir+'Face.png',face)
    const svg = body=>Buffer.from('<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 128 128">'+body+'</svg>')
    // Flying brass boss and glancing impact, in the shared renderer's effect slots.
    await add('Ember',svg('<path fill="#503443" d="M3 64L64 18L125 64L64 110Z"/><path fill="#ffda90" d="M10 64L64 24L118 64L64 104Z"/><path fill="#c68a49" d="M10 64H118L64 104Z"/><path fill="#fff0ba" d="M10 64L64 24L78 64Z"/>'))
    await add('Flash',svg('<path fill="#ffd689" d="M5 48L49 51L39 18L70 49L110 4L86 58L125 76L81 76L94 114L62 87L17 124L43 75Z"/><path fill="#fff6cf" d="M25 63L61 56L87 39L72 62L93 71L68 72L46 92L54 70Z"/>'))
    await add('Ripple',svg('<circle fill="none" stroke="#b7d5ff" stroke-width="6" cx="64" cy="64" r="56"/><circle fill="none" stroke="#ffe0a6" stroke-width="2" cx="64" cy="64" r="48"/>'))
    const png = await sharp({create:{width:768,height:768,channels:4,background:'#00000000'}}).composite(layers).png().toBuffer()
    fs.writeFileSync(dir+'Atlas.png',png)
    return PNG.sync.read(png).data
}

const cues = {Idle:-1,Attack:10,Cover:14,Hit:3,Victory:-1}
const lengths = {Idle:48,Attack:30,Cover:42,Hit:14,Victory:34}
const frames = {}, launch = {}
const round = n=>Math.round(n*100)/100
function smooth(t) {
    const x = Math.min(1,Math.max(0,t))
    return x*x*(3-2*x)
}
function pose(move,i,n) {
    const row=[]
    function layer(name,x,y,w,h,deg=0,u=.5,v=.5,alpha=1) {
        const a=deg*Math.PI/180
        function point(s,t) {
            const dx=(s-u)*w, dy=(t-v)*h
            return [round(x+dx*Math.cos(a)-dy*Math.sin(a)), round(y+dx*Math.sin(a)+dy*Math.cos(a))]
        }
        row.push([name,...point(.5,.5),round(w),round(h),round(deg),round(alpha)])
        return point
    }
    const arc=(a,b,c,d)=>smooth((i-a)/(b-a))*(1-smooth((i-c)/(d-c)))
    const attack=move==='Attack', cover=move==='Cover', victory=move==='Victory'
    const breath=move==='Idle' ? (1-Math.cos(i*2*Math.PI/n))/2 : 0
    const wind=attack?arc(0,5,5,9):0
    const punch=attack?arc(5,10,11,22):0
    const tuck=cover?arc(0,6,6,12):0
    const brace=cover?arc(6,13,22,39):0
    const block=cover?arc(10,14,15,21):0
    const hurt=move==='Hit'?arc(0,3,4,13):0
    const cheer=victory?arc(0,9,19,32):0
    const x=181+13*wind-5*punch+6*tuck-7*brace+14*hurt
    const y=230-3*breath+4*wind-5*punch+7*tuck-9*brace+6*block+6*hurt-15*cheer
    const lean=4*wind-6*punch-2*brace+5*hurt+4*cheer
    // Fixed ground contact, both thighs reach up under the animated belt.
    layer('Rear',290,335,147,116-(y-230)*.64,(x-181)*.28,.8,1)
    layer('Front',78,335,105,123-(y-230)*.7,(x-181)*.24,.31,1)
    const torso=layer('Chest',x,y,212,218,lean,.5,.64)
    const shoulder=torso(.115,.23)
    const arm=layer('Fist',...shoulder,121,166,14+1.4*breath-21*wind+41*punch-8*tuck+12*brace-12*hurt+17*cheer,.35,.17)
    const face=hurt>.4?'Hurt':(punch>.48||brace>.73||cheer>.5)?'Roar':'Head'
    layer(face,...torso(.32,face==='Roar' ? .315 : .27),193,174,lean-6-3*breath+6*block+8*hurt+8*cheer,.58,.58)
    const shield=layer('Shield',x+34-66*brace+8*wind+12*punch,y-53-10*brace+3*block-12*cheer,
        130+79*brace+9*hurt,232+4*brace,-4+8*tuck+8*hurt+5*punch-4*brace,.09,.49)
    if (attack && i===9) launch.Attack=[i,...arm(.74,.82)]
    if (cover && i===11) launch.Cover=[i,...shield(.72,.5)]
    if (cover && i>=11 && i<=27) {
        const t=(i-11)/16
        layer('Ripple',180,323,195+165*t,37+34*t,0,.5,.5,.85*Math.sin(t*Math.PI))
        const light=arc(11,14,15,22)
        layer('Flash',...shield(.72,.5),64*light+6,64*light+6,10*i,.5,.5,.86*light)
    }
    return row
}
function pack(prefix,bytes) {
    const data=z.zstdCompressSync(bytes,{params:{[z.constants.ZSTD_c_compressionLevel]:15,[z.constants.ZSTD_c_contentSizeFlag]:1}})
    if (!bytes.equals(z.zstdDecompressSync(data))) throw Error('Zstd round trip failed')
    const chunks=data.toString('base64').match(/.{1,119000}/g)
    fs.mkdirSync(path.join(src,folder),{recursive:true})
    chunks.forEach((v,i)=>fs.writeFileSync(path.join(src,folder,prefix+(i+1)+'.luau'),'return "'+v+'"\n'))
    return chunks.length
}
async function main() {
    const pixels=await buildAtlas()
    for (const [move,n] of Object.entries(lengths)) {
        frames[move]=Array.from({length:n},(_,i)=>pose(move,i,n))
    }
    const clips={unit:'Shieldbearer',design:'Minotaur 29',fps:24,baseline:[180,335],regions,cues,keys:['Cover'],frames,launch}
    const raw=JSON.stringify(clips)
    fs.writeFileSync(dir+'clips.json',raw+'\n')
    if (pack('Clips',Buffer.from(raw))!==1) throw Error('Expected one clip module')
    const chunks=pack('Pixels',pixels)
    const file=path.join(src,'Index.luau')
    const source=fs.readFileSync(file,'utf8')
    const current=source.match(/\[==\[([\s\S]+?)\]==\]/)[1]
    const index=JSON.parse(current)
    index.Shieldbearer={id:'Shieldbearer',dir:folder,hero:false,keys:['Cover'],chunks,enemy:true,color:'#506ea0',kind:'stone',cues}
    fs.writeFileSync(file,source.replace(current,JSON.stringify(index)))
    console.log(chunks,'pixel modules',launch)
}
main().catch(e=>{ console.error(e); process.exitCode=1 })


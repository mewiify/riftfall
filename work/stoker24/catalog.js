const fs=require('fs'),p=require('path'),catalog=process.argv[2],raw=fs.readFileSync(catalog,'utf8'),nl=raw.includes('\r\n')?'\r\n':'\n'
const pos=raw.indexOf('### Stoker v4 · Updated playable proportions')
if(pos<0||raw.includes('Assets/Stoker/Basic-Attack-24fps'))throw Error('check catalog')
function link(file,title){let f='Assets/Stoker/Basic-Attack-24fps/'+file;if(!fs.existsSync(p.join(p.dirname(catalog),f)))throw Error(f);return '['+title+']('+encodeURI(f)+')'}
let entry=[
'### Stoker · Basic attack export · 2026-12-15',
'This standalone animation follows Earl’s supplied drawing with the broader stance, shoulder hammer and fixed furnace. Stoker steps toward screen left, swings through a white and gold arc, and recovers. The contact pose and metal bash land on the eighth frame at 24 FPS. Both accelerated versions preserve the contact pose. The running game still uses the Stoker v4.1 rig in Riftfall Game/src/client/StokerArt.',
'![[05 Art and Audio/Assets/Stoker/Basic-Attack-24fps/Stoker-Preview.webp|520]]',
['1x','2x','3x'].map(n=>link('Stoker-'+n+'.webm',n+' with sound')+' · '+link('Stoker-'+n+'.png',n+' APNG')+' · '+link('Stoker-'+n+'.wav',n+' WAV')).join('  '+nl),
[link('Build/Stoker.png','Reference'),link('Frames/','36 RGBA frames'),link('Stoker-Atlas.png','6 × 6 atlas'),...[1,2,3].map(i=>link('Stoker-Page-'+i+'.png','Page '+i)),link('Timing.json','Timing and anchors'),link('Read me.txt','Import guide'),link('Build/','Animation and audio code')].join(' · '),
'Verified identical first and last PNGs, clear frame margins, three transparent animated PNGs and three WebM files with alpha and stereo audio. These are export checks. This clip has not been installed in Studio.'
].join(nl+nl)+nl+nl
if(fs.readFileSync(catalog,'utf8')!==raw)throw Error('concurrent edit')
fs.writeFileSync(catalog,raw.slice(0,pos)+entry+raw.slice(pos))
console.log('linked',fs.readFileSync(catalog,'utf8').includes(entry))

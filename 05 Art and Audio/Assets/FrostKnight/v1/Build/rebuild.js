const fs=require('fs'),{execFileSync}=require('node:child_process')
process.chdir(__dirname)
for(const dir of ['pack/Rig/Parts','pack/Rig/Faces','pack/Poses','pack/Portraits','pack/Icons','pack/Spells','pack/Animation','FrostKnightArt','test/art/heroes/frost_knight'])fs.mkdirSync(dir,{recursive:true})
fs.copyFileSync('FrostKnight-v1.png','pack/Poses/Idle.png')
for(const file of ['build','motion','bounds','bake','godot','rigCompare','board','verify'])execFileSync(process.execPath,[file+'.js'],{stdio:'inherit'})


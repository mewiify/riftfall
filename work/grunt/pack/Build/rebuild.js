const fs=require('node:fs'),{execFileSync}=require('node:child_process')
process.chdir(__dirname)
for(const dir of ['pack/Rig/Parts','pack/Rig/Faces','pack/Poses','pack/Portraits','pack/Spells','pack/Animation','GruntArt','test/art/enemies/grunt'])fs.mkdirSync(dir,{recursive:true})
fs.copyFileSync('Grunt-v1.png','pack/Poses/Idle.png')
for(const file of ['build','motion','bounds','bake','godot','rigCompare','board','verify'])execFileSync(process.execPath,[file+'.js'],{stdio:'inherit'})


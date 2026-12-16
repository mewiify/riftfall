const fs=require('fs'),data=require('./pack/Rig/motion.json'),dir='test/art/enemies/grunt/',root='res://art/enemies/grunt/'
for(let path of ['Rig/Parts','Rig/Faces','Spells','Portraits'])fs.cpSync('pack/'+path,dir+path,{recursive:true})
let t='[gd_scene format=3]\n\n[ext_resource type="Script" path="'+root+'grunt.gd" id="1"]\n',body='\n[node name="Grunt" type="Node2D"]\nscript = ExtResource("1")\n'
for(let [i,[name,x,y,w,h,a]] of data.motion.Idle[0].entries()){
let file=i<data.layers.length-3?'Rig/Parts/':'Spells/'
t+='[ext_resource type="Texture2D" path="'+root+file+name+'.png" id="'+(i+2)+'"]\n'
body+='\n[node name="'+name+'" type="Sprite2D" parent="."]\ntexture = ExtResource("'+(i+2)+'")\nposition = Vector2('+(x-632)+', '+(y-1337)+')\n'+(w==0?'visible = false\n':'')
}
fs.writeFileSync(dir+'Grunt.tscn',t+body)
fs.writeFileSync(dir+'poses.gd','extends RefCounted\nconst CLIPS = '+JSON.stringify(data.motion).replaceAll('[[[','[\n[[').replaceAll(']],[[',']],\n[[')+'\n')


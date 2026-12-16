const sharp=require('sharp')
sharp('pack/Rig/Assembled.png').extract({left:298,top:730,width:246,height:220}).resize(738).toFile('grip2.png')
sharp('pack/Rig/Assembled.png').extract({left:500,top:535,width:450,height:250}).resize(640).toFile('joint.png')

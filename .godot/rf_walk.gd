extends SceneTree
func _initialize():
	call_deferred("go")
func go():
	var view:=SubViewport.new()
	view.size=Vector2i(1520,1240)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	RenderingServer.set_default_clear_color(Color("474358"))
	var i:=0
	for pair in [["Walk",0],["Walk",6],["Walk",11],["Walk",17],["Walk",23],["Walk",28],["Walk",34],["Walk",40],["Walk",45],["Walk",51],["Walk",57],["Walk",62],["Idle",0],["Attack",31],["Lunge",31],["Hit",14]]:
		var rig=load("res://art/enemies/grunt/SkeletonTest/GruntRig.tscn").instantiate()
		view.add_child(rig)
		rig.position=Vector2(211+(i%4)*380,295+int(i/4)*310)
		rig.scale=Vector2.ONE*0.205
		rig.play(pair[0])
		rig.cancel_blend()
		rig.player.pause()
		rig.player.seek(pair[1]/60.0+0.0001,true,true)
		var ov:=Node2D.new()
		view.add_child(ov)
		ov.z_index=50
		ov.draw.connect(func():
			for side in ["R","L"]:
				var path:=PackedVector2Array()
				for b in ["Leg","Shin","Foot"]:
					var bone:Bone2D=rig.find_child(b+side)
					path.append(bone.global_position)
					if b=="Foot": path.append(bone.to_global(Vector2.RIGHT.rotated(bone.get_bone_angle())*bone.get_length()))
				var color:=Color("eeae69") if side=="R" else Color("83fbd8")
				ov.draw_polyline(path,color,2.0,true)
				for poi in path: ov.draw_circle(poi,3,color)
		)
		i+=1
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	print(view.get_texture().get_image().save_png("res://.godot/rf_review.png"))
	quit()

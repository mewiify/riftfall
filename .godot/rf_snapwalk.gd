extends SceneTree
func _initialize():
	call_deferred("capture")
func capture():
	var stage=load("res://art/enemies/grunt/SkeletonTest/GruntTest.tscn").instantiate()
	root.add_child(stage)
	stage._select(1)
	stage.show_bones=true
	stage._seek(15.0/67)
	await process_frame
	await RenderingServer.frame_post_draw
	print(root.get_texture().get_image().save_png("res://.godot/rf_stage.png"))
	stage._seek(42.0/67)
	stage.show_bones=true
	stage.ik=false
	await process_frame
	await RenderingServer.frame_post_draw
	print(root.get_texture().get_image().save_png("res://.godot/rf_pause.png"))
	quit()

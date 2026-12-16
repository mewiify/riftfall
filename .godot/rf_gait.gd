extends SceneTree
var failed:=0
func _initialize():
	call_deferred("go")
func require(test:bool,label:String):
	if not test:
		failed+=1
		if failed<7: print("FAIL ",label)
func go():
	root.size=Vector2i(1152,648)
	var scene=load("res://main.tscn").instantiate()
	root.add_child(scene)
	var s=scene.get_node("GruntTest")
	var rig=s.rig
	var p=rig.player
	for clip in s.CLIPS:
		s._activate(clip)
		rig.cancel_blend()
		s._pause(true)
		var length:=roundi(60*p.current_animation_length)
		var smallest:=INF
		var drift:=0.0
		var floor_x:={}
		var root_at_start:float=rig.position.x
		for j in range(length*4):
			var phase:=j/float(length*4)
			p.seek(j/240.0,true,true)
			for side in ["R","L"]:
				var hip:Vector2=rig.find_child("Leg"+side).global_position
				var knee:Vector2=rig.find_child("Shin"+side).global_position
				var foot:Bone2D=rig.find_child("Foot"+side)
				var ankle:=foot.global_position
				var toe:=foot.to_global(Vector2.RIGHT.rotated(foot.get_bone_angle())*foot.get_length())
				var bend:float=(ankle-hip).normalized().cross(knee-hip)/rig.scale.x
				smallest=minf(smallest,bend)
				require(bend>12.0,"knee "+clip+side+" "+str(j)+" "+str(bend))
				require(toe.x<ankle.x,"boot points backward "+clip+side)
				if clip=="Walk":
					var leg_phase:=fposmod(phase+0.02+(0 if side=="L" else 0.5),1)
					var local:Vector2=rig.to_local(ankle)
					if leg_phase<0.54:
						var x:float=ankle.x-s.ground_phase*rig.scale.x
						if not floor_x.has(side): floor_x[side]=x
						drift=maxf(drift,absf(x-floor_x[side]))
						require(absf(local.y+127.0)<0.35,"plant y")
					else:
						floor_x.erase(side)
						if leg_phase>0.7 and leg_phase<0.85:
							require(local.y<-166,"moving toe clears ground")
			if clip=="Walk" and j==length*4-1:
				require(root_at_start-rig.position.x>70,"leftward travel")
		print(clip," min forward knee offset ",smallest," stance drift pixels ",drift," travel ",root_at_start-rig.position.x)
		require(drift<0.5,"stance slides")
	s._activate("Walk")
	var prev:float=rig.position.x
	for i in 151:
		await process_frame
		require(absf(rig.position.x-prev)<4.0,"jump at loop")
		prev=rig.position.x
	print("gait test failures ",failed)
	quit(failed)

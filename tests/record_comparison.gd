extends SceneTree
## Draw both materials from one simulation. Pause physics during the second exposure.
func _initialize() -> void:
	call_deferred("_record")

func _record() -> void:
	var out_dir:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):out_dir=arg.trim_prefix("--out=")
	if out_dir.is_empty():quit(2);return
	for name in ["storm","hiroshige"]:
		if DirAccess.make_dir_recursive_absolute(out_dir.path_join(name))!=OK:quit(3);return
	ProjectSettings.set_setting("rendering/anti_aliasing/quality/use_taa",false)
	var view:=SubViewport.new()
	view.size=Vector2i(960,540)
	view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var demo=preload("res://demo/sea.tscn").instantiate()
	view.add_child(demo)
	demo.set_process(false)
	demo.set_light_study(3)
	var first:=Vector3.ZERO
	var traveled:=0.
	for i in range(-65,120):
		paused=false
		demo.set_treatment(0)
		demo.ocean.spray.speed_scale=1.
		demo._process(1./30.)
		if i==-42:
			demo.toggle_buoy()
			if not is_instance_valid(demo.buoy):quit(4);return
			first=demo.buoy.global_position
		if is_instance_valid(demo.buoy):
			var buoy_pos:Vector3=demo.buoy.global_position
			# Leave open water ahead of the buoy so the passing wave is legible.
			var aim:=Vector3(buoy_pos.x,lerpf(demo.heave,buoy_pos.y,.48)+.70,buoy_pos.z)
			demo.eye.look_at(aim+demo.eye.global_basis.x*1.2,Vector3.UP)
			traveled=maxf(traveled,first.distance_to(buoy_pos))
		await process_frame
		await RenderingServer.frame_post_draw
		if i<0:continue
		var name:="%04d.png"%i
		var pose:Transform3D=demo.buoy.global_transform
		var camera_pose:Transform3D=demo.eye.global_transform
		var stamp:float=demo.ocean.clock
		if view.get_texture().get_image().save_png(out_dir.path_join("storm").path_join(name))!=OK:quit(5);return
		paused=true
		demo.ocean.spray.speed_scale=0.
		demo.set_treatment(2)
		await process_frame
		await RenderingServer.frame_post_draw
		if demo.buoy.global_transform!=pose or demo.eye.global_transform!=camera_pose or demo.ocean.clock!=stamp:
			push_error("Paired exposures diverged");quit(6);return
		if view.get_texture().get_image().save_png(out_dir.path_join("hiroshige").path_join(name))!=OK:quit(7);return
	paused=false
	if traveled<.4 or demo.buoy.wet_steps<10:quit(8);return
	print("PAIRED_BUOY_OK 120 frame pairs, shared buoy and camera, travel_m=",traveled," wet_ticks=",demo.buoy.wet_steps)
	quit()

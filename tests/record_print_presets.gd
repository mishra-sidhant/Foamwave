extends SceneTree
## Record the two resources against one camera and one evolving foam history.
const LOOKS := [
	preload("res://addons/foamwave/print/presets/celadon.tres"),
	preload("res://addons/foamwave/print/presets/vermilion.tres")
]
const FRAME_COUNT := 210

func _initialize() -> void:
	call_deferred("_record")

func _record() -> void:
	var folder := ""
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--out="):folder=arg.trim_prefix("--out=")
	if folder.is_empty():quit(2);return
	for look:FoamwavePrintPreset in LOOKS:
		if DirAccess.make_dir_recursive_absolute(folder.path_join(look.resource_name))!=OK:quit(3);return
	var view := SubViewport.new()
	view.size = Vector2i(1280,720)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var scene = preload("res://demo/sea.tscn").instantiate()
	view.add_child(scene)
	scene.set_process(false)
	scene.target=Vector2(9.,8.)
	scene.height_offset=4.60
	scene.pitch=-.125
	scene.set_light_study(0)
	var journal:=FileAccess.open(folder.path_join("frames.csv"),FileAccess.WRITE)
	journal.store_line("frame,wave_time,camera_x,camera_y,camera_z,probe_height")
	for i in range(-35,FRAME_COUNT):
		scene.ocean.spray.speed_scale=1.
		scene._process(1./30.)
		if i<0 or (args.has("--stills") and i not in [24,103,184]):
			await process_frame
			await RenderingServer.frame_post_draw
			continue
		var camera:Transform3D=scene.eye.global_transform
		var stamp:float=scene.ocean.clock
		var displacement:RID=scene.ocean.displacement.texture_rd_rid
		var foam:RID=scene.ocean.slope.texture_rd_rid
		for look:FoamwavePrintPreset in LOOKS:
			scene.ocean.print_preset=look
			await process_frame
			await RenderingServer.frame_post_draw
			if scene.eye.global_transform!=camera or scene.ocean.clock!=stamp or scene.ocean.displacement.texture_rd_rid!=displacement or scene.ocean.slope.texture_rd_rid!=foam:
				push_error("The water or camera changed between print exposures");quit(4);return
			var image:=view.get_texture().get_image()
			var path:=folder.path_join(look.resource_name).path_join("%04d.png"%i)
			if image.save_png(path)!=OK:quit(5);return
			scene.ocean.spray.speed_scale=0.
		var water:Dictionary=scene.ocean.sample_surface(scene.target)
		if water.is_empty():quit(6);return
		journal.store_line("%d,%.8f,%.6f,%.6f,%.6f,%.6f"%[i,stamp,camera.origin.x,camera.origin.y,camera.origin.z,water.height])
	journal.close()
	print("PRINT_PRESET_RECORD_OK ",view.size," stills=",args.has("--stills"))
	quit()

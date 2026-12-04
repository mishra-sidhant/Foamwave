extends SceneTree

func _initialize() -> void:
	call_deferred("_check")

func _check() -> void:
	var path:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):path=arg.trim_prefix("--out=")
	if path.is_empty():quit(2);return
	DirAccess.make_dir_recursive_absolute(path)
	var scene:=preload("res://demo/storm.tscn").instantiate()
	if OS.get_cmdline_user_args().has("--economy"):scene.get_node("Ocean").quality=FoamwaveOcean.Quality.ECONOMY
	root.add_child(scene)
	for i in 70:
		await process_frame
		await RenderingServer.frame_post_draw
	scene.paused=true
	scene.ocean.spray.speed_scale=0.
	for item in ["complete","surface_only","whitecaps"]:
		if item=="surface_only":scene.ocean.spray.visible=false
		if item=="whitecaps":scene.ocean.material.set_shader_parameter("diagnostic_foam",true)
		for t in 12:
			await process_frame
			await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(path.path_join(item+".png"))
	var rd:=RenderingServer.get_rendering_device()
	for band in 4:
		for entry in ["displacement_map","normal_map"]:
			var bytes:=rd.texture_get_data(scene.ocean.solver.descriptors[entry].rid,band)
			if bytes.size()!=scene.ocean.solver.map_size**2*8:push_error("Unexpected actual GPU field size");quit(3);return
			var file:=FileAccess.open(path.path_join(entry+str(band)+".f16"),FileAccess.WRITE)
			file.store_buffer(bytes)
			file.close()
	scene.set_process(false)
	root.use_taa=false
	var env:Environment=scene.get_node("Weather").environment
	env.tonemap_mode=Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure=1.0
	env.fog_enabled=false
	var camera:Camera3D=scene.eye
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=68.
	camera.position=Vector3(scene.target.x,80.,scene.target.y)
	camera.rotation=Vector3(-PI/2.,0.,0.)
	var probe:FoamwaveProbeField=scene.ocean.probes
	# Sample the frozen frame. Wait out any earlier asynchronous request.
	for t in 12:await process_frame
	probe.timestamp=-100.
	probe.request(scene.target,scene.ocean.clock)
	for t in 16:await process_frame
	var foam_img:=root.get_texture().get_image()
	var hits:=0
	var pixels:=0
	for z in range(4,foam_img.get_height()-4,4):
		for x in range(4,foam_img.get_width()-4,4):
			pixels+=1
			if foam_img.get_pixel(x,z).srgb_to_linear().r>.5:hits+=1
	print("Projected mature whitewater >0.5 coverage: ",float(hits)/pixels)
	scene.ocean.material.set_shader_parameter("diagnostic_foam",false)
	scene.ocean.material.set_shader_parameter("diagnostic_height",true)
	for j in 8:await process_frame
	await RenderingServer.frame_post_draw
	var height_img:=root.get_texture().get_image()
	var errors:=PackedFloat32Array()
	for z in range(-13,14,2):
		for x in range(-21,22,2):
			var location:=probe.origin+Vector2(32+x,32+z)*FoamwaveProbeField.SPACING
			var sample:=probe.sample_surface(location,probe.timestamp)
			var pixel:=Vector2i(camera.unproject_position(Vector3(location.x,0,location.y)))
			if not Rect2i(0,0,height_img.get_width(),height_img.get_height()).has_point(pixel):continue
			var c:=height_img.get_pixelv(pixel).srgb_to_linear()
			if absf(c.g-.25)>.024 or absf(c.b-.75)>.035:
				push_error("Height pass color calibration failed: "+str(c))
				quit(4)
				return
			errors.append(absf(sample.height-(c.r*32.-16.)))
	errors.sort()
	if errors.size()<190 or errors[floori(errors.size()*.95)]>.53:
		push_error("Water collision and rendered height diverge, samples="+str(errors.size())+" p95="+str(errors[floori(errors.size()*.95)]))
		quit(5)
		return
	print("Height probe compared with rendered geometry at ",errors.size()," positions: median ",errors[errors.size()/2]," m, p95 ",errors[floori(errors.size()*.95)]," m")
	print("STORM_FIELD_OK")
	quit()

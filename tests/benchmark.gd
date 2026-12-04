extends SceneTree

var wide:=false

func _initialize() -> void:
	call_deferred("_bench")

func _bench() -> void:
	var view:=SubViewport.new()
	view.size=root.size
	view.own_world_3d=true
	view.use_taa=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var demo:=preload("res://demo/storm.tscn").instantiate()
	var args:=OS.get_cmdline_user_args()
	var replay:=args.has("--replay")
	wide=args.has("--wide")
	if args.has("--hiroshige"):demo.treatment=2
	if args.has("--economy"):demo.get_node("Ocean").quality=FoamwaveOcean.Quality.ECONOMY
	view.add_child(demo)
	var lighting:=["--dawn","--midday","--late-sun","--moonlight"]
	for index in lighting.size():
		if args.has(lighting[index]):demo.set_light_study(index+1)
	if replay:demo.set_process(false)
	var viewport:=view.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	var wall:=PackedFloat32Array()
	var gpu:=PackedFloat32Array()
	for i in 120:
		if replay:_move(demo,i)
		await process_frame
		await RenderingServer.frame_post_draw
	var start_frame:=view.get_texture().get_image()
	var start:=Time.get_ticks_usec()
	var last:=start
	while (wall.size()<3600 if replay else wall.size()<480 or Time.get_ticks_usec()-start<5_000_000):
		if replay:_move(demo,wall.size()+120)
		await process_frame
		await RenderingServer.frame_post_draw
		var now:=Time.get_ticks_usec()
		wall.append((now-last)/1000.)
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
		last=now
	var end_frame:=view.get_texture().get_image()
	var elapsed:=(Time.get_ticks_usec()-start)/1000000.
	if start_frame.get_data()==end_frame.get_data() or not demo.ocean.active or demo.ocean.probes.data.is_empty():
		push_error("Benchmark viewport failed to draw moving simulated water");quit(2);return
	wall.sort()
	gpu.sort()
	var median:=wall.size()/2
	var p95:=floori(wall.size()*.95)
	print("STORM_TIMINGS ",RenderingServer.get_video_adapter_name()," offscreen=",view.size," fft=",demo.ocean.solver.map_size," samples=",wall.size()," wall_seconds=",elapsed," wall_ms_p50=",wall[median]," wall_ms_p95=",wall[p95]," viewport_gpu_ms_p50=",gpu[median]," viewport_gpu_ms_p95=",gpu[p95])
	quit()


func _move(demo:Node3D,frame:int) -> void:
	var t:=float(frame)/60.
	var center:=(Vector2(17.,2.5) if wide else Vector2(5.,12.))+Vector2(-.43,-.21)*t
	demo.ocean.advance(1./60.,center)
	demo.eye.position=Vector3(center.x,(6.1 if wide else 3.5)+.38*sin(t*.54),center.y)
	demo.eye.rotation=Vector3((-.148 if wide else -.09)+.016*sin(t*.47),2.24+.055*sin(t*.35),.009*sin(t*.57+.7))

extends SceneTree

func _initialize() -> void:
	call_deferred("_check")

func _press(scene:Node, key:Key) -> void:
	var event:=InputEventKey.new()
	event.keycode=key
	event.pressed=true
	scene._input(event)

func _check() -> void:
	var view:=SubViewport.new()
	view.own_world_3d=true
	view.size=Vector2i(640,360)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var scene=preload("res://demo/sea.tscn").instantiate()
	view.add_child(scene)
	for i in 35:
		await process_frame
		await RenderingServer.frame_post_draw
	if scene.shot!=3 or scene.light_study!=0 or not scene.ocean.active:
		push_error("Unexpected startup camera, light or GPU state");quit(2);return
	_press(scene,KEY_SPACE)
	var time:float=scene.ocean.clock
	var pose:Transform3D=scene.eye.transform
	var field:RID=scene.ocean.displacement.texture_rd_rid
	var water:Dictionary=scene.ocean.sample_surface(scene.target)
	if water.is_empty():quit(3);return
	for key in [KEY_7,KEY_8,KEY_9,KEY_0,KEY_F1,KEY_F3,KEY_F2,KEY_P]:
		_press(scene,key)
		var lit:bool=scene.treatment==2 and scene.light_study!=0
		if bool(scene.ocean.printed.get_shader_parameter("use_daylight"))!=lit:
			push_error("Wrong water lighting after key %d"%key);quit(4);return
		if scene.ocean.clock!=time or scene.eye.transform!=pose or scene.ocean.displacement.texture_rd_rid!=field:
			push_error("Lost paused wave or camera state");quit(5);return
		if scene.ocean.sample_surface(scene.target)!=water or scene.ocean.spray.speed_scale!=0.:
			push_error("Exposure switch changed a surface probe or restarted spray");quit(6);return
	_press(scene,KEY_1)
	_press(scene,KEY_V)
	if scene.shot!=3 or scene.height_offset!=6.1:quit(7);return
	_press(scene,KEY_0)
	for key in [KEY_4,KEY_6,KEY_5]:
		_press(scene,key)
		if scene.light_study!=4 or scene.sea_state!=key-KEY_4:quit(8);return
	_press(scene,KEY_F3)
	if scene.get_node("FilteredSun").transform!=scene.original_sun_transform:quit(9);return
	print("LIGHT_CONTROLS_OK wide, all four exposures, paper proof, Hokusai, photographic, sea states and paused wave state")
	quit()

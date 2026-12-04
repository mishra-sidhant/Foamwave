extends SceneTree
## Also runs when copied beside a fresh project containing only the addon ZIP.
func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	var stage:=SubViewport.new()
	stage.size=Vector2i(640,360)
	stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	stage.own_world_3d=true
	root.add_child(stage)
	var eye:=Camera3D.new()
	stage.add_child(eye)
	eye.position=Vector3(10.,6.,14.)
	eye.look_at(Vector3(-2.,0.,4.))
	var daylight:=DirectionalLight3D.new()
	stage.add_child(daylight)
	daylight.rotation_degrees=Vector3(-42.,30.,0.)
	var sea:FoamwaveOcean3D=preload("res://addons/foamwave/ocean.tscn").instantiate()
	sea.quality=FoamwaveOcean.Quality.ECONOMY
	stage.add_child(sea)
	for i in 60:
		await process_frame
		await RenderingServer.frame_post_draw
	var point:=Vector2(eye.position.x,eye.position.z)
	if not sea.active or sea.clock<.1 or sea.sample_surface(point).is_empty() or stage.get_camera_3d()!=eye:
		push_error("Drop-in did not advance in the host world");quit(2);return
	var hull:=RigidBody3D.new()
	hull.mass=100.
	var shape:=CollisionShape3D.new()
	shape.shape=SphereShape3D.new()
	hull.add_child(shape)
	var support:=FoamwaveFloat3D.new()
	support.ocean=sea
	support.waterplane_area_m2=.7
	hull.add_child(support)
	hull.position=Vector3(point.x,sea.sample_surface(point).height-2.,point.y)
	stage.add_child(hull)
	for i in 5:await physics_frame
	if hull.linear_velocity.y<=0.:
		push_error("The float point failed to support a host rigid body");quit(6);return
	var original:=stage.get_texture().get_image()
	var field:=sea.displacement.texture_rd_rid
	var time:=sea.clock
	sea.appearance=0
	sea.weather=2
	sea.appearance=2
	sea.print_light=3
	if sea.clock!=time or sea.displacement.texture_rd_rid!=field or not sea.strike_water(point):
		push_error("Changing appearance lost simulation state");quit(3);return
	for i in 16:
		await process_frame
		await RenderingServer.frame_post_draw
	if sea.impacts.is_empty() or original.get_data()==stage.get_texture().get_image().get_data():
		push_error("Missing impact or moving water");quit(4);return
	if not bool(sea.printed.get_shader_parameter("use_daylight")) or not sea.sample_surface(point+Vector2(400.,400.)).is_empty():
		push_error("Lighting or query bounds check failed");quit(5);return
	print("FOAMWAVE_ADDON_OK clean host camera, live GPU water, surface query, local impact, appearance and lighting")
	quit()

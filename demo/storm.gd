extends Node3D

@export_enum("Photographic","Hokusai","Hiroshige") var treatment:=0
@export_enum("Quiet","Original","Gale") var sea_state:=1
@export_enum("Paper proof","Dawn","Midday","Late sun","Moonlight") var light_study:=0
@export var start_wide:=false
var original_sun_transform:Transform3D
var original_sun_color:Color
var original_sun_energy:float
@onready var weather:WorldEnvironment=$Weather
var storm_environment:Environment
var print_environment:=Environment.new()
var quiet_ambience:=AudioStreamPlayer.new()
var last_mix:=Vector2(-1.,-1.)
var sky_ink:=ShaderMaterial.new()
var keyblock:=MeshInstance3D.new()
@onready var ocean: FoamwaveOcean=$Ocean
@onready var eye: Camera3D=$Camera
var clock:=0.
var paused:=false
var roaming:=false
var yaw:=-.34
var pitch:=-.102
var height_offset:=6.0
var target:=Vector2(16.,28.)
var heave:=0.
var shots:=[Vector2(16.,28.),Vector2(-105.,121.),Vector2(201.,-29.)]
var shot:=0
var buoy:RigidBody3D

func _enter_tree() -> void:
	# Configure the first FFT warm-up before the ocean child's ready callback.
	$Ocean.set_sea_state(sea_state,true)

func _ready() -> void:
	quiet_ambience.stream=preload("res://demo/environment/quiet.wav")
	add_child(quiet_ambience)
	quiet_ambience.play()
	_mix_weather()
	storm_environment=weather.environment
	sky_ink.shader=preload("res://addons/foamwave/print/sky.gdshader")
	sky_ink.set_shader_parameter("paper_fibre",preload("res://addons/foamwave/print/cuts/paper.png"))
	var sky:=Sky.new()
	sky.sky_material=sky_ink
	print_environment.background_mode=Environment.BG_SKY
	print_environment.sky=sky
	var contour:=ShaderMaterial.new()
	contour.shader=preload("res://addons/foamwave/print/contours.gdshader")
	contour.render_priority=2
	var sheet:=QuadMesh.new()
	sheet.size=Vector2(2,2)
	keyblock.mesh=sheet
	keyblock.material_override=contour
	keyblock.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	keyblock.extra_cull_margin=16.
	eye.add_child(keyblock)
	keyblock.position.z=-1.
	original_sun_transform=$FilteredSun.transform
	original_sun_color=$FilteredSun.light_color
	original_sun_energy=$FilteredSun.light_energy
	ocean.print_preset_changed.connect(_refresh_print_light)
	if start_wide:shot=3
	set_treatment(treatment)
	reset_view()

func set_treatment(value:int) -> void:
	treatment=clampi(value,0,2)
	ocean.set_treatment(treatment)
	keyblock.visible=treatment!=0
	sky_ink.set_shader_parameter("satta",treatment==2)
	weather.environment=storm_environment if treatment==0 else print_environment
	get_viewport().use_taa=bool(ProjectSettings.get_setting("rendering/anti_aliasing/quality/use_taa")) and treatment==0

	set_light_study(light_study)

func _refresh_print_light() -> void:
	preload("res://demo/showcase_daylight.gd").apply(self,light_study)

func set_light_study(value:int) -> void:
	light_study=clampi(value,0,4)
	_refresh_print_light()

func reset_view() -> void:
	if shot==3:
		target=Vector2(17.,2.5)
		height_offset=6.1
		yaw=2.24
		pitch=-.148
		roaming=false
		heave=0.
		_pose(0.)
		return
	target=shots[shot]
	height_offset=[4.3,3.6,8.8][shot]
	yaw=[-.34,.72,-1.44][shot]
	pitch=[-.102,-.055,-.18][shot]
	if treatment!=0:
		target=[Vector2(5.,12.),Vector2(-3.,27.),Vector2(39.,46.)][shot]
		yaw=[2.24,-1.23,.84][shot]
		pitch=[-.079,-.052,-.17][shot]
		height_offset=[2.68,2.55,5.65][shot]
	roaming=false
	heave=0.
	_pose(0.)

func _process(delta: float) -> void:
	delta=minf(delta,.09)
	var dir:=Vector2(Input.get_axis("ui_left","ui_right"),0.)
	dir.x+=float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A))
	dir.y+=float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W))
	if not dir.is_zero_approx():
		roaming=true
		var step:=dir.normalized().rotated(-yaw)*delta*(18. if Input.is_key_pressed(KEY_SHIFT) else 6.)
		target+=step
	if not paused:
		clock+=delta
		if not roaming:target+=Vector2(-.43,-.21)*delta
		ocean.advance(delta,target)
		_mix_weather()
	_pose(delta)

func _mix_weather() -> void:
	var weights:=ocean.weather_weights
	if weights==last_mix:return
	last_mix=weights
	quiet_ambience.volume_db=linear_to_db(maxf(.00001,weights.x))
	$WindAndSea.volume_db=linear_to_db(maxf(.00001,(1.-weights.x)*db_to_linear(-3.+1.5*weights.y)))

func _pose(delta: float) -> void:
	var sample:=ocean.sample_surface(target)
	if not sample.is_empty():
		var goal:float=sample.height
		heave=lerpf(heave,goal,1.-exp(-.74*delta))
		heave=maxf(heave,goal+.95-height_offset)
	eye.position=Vector3(target.x,height_offset+heave,target.y)
	eye.rotation=Vector3(pitch+.007*sin(clock*.78),yaw,.009*sin(clock*.57+.7))

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_RIGHT:
			Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if event.pressed else Input.MOUSE_MODE_VISIBLE
		if event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_UP:height_offset=minf(27.,height_offset+1.)
		if event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_DOWN:height_offset=maxf(2.,height_offset-1.)
		if event.pressed and event.button_index==MOUSE_BUTTON_LEFT and not paused:_hit(event.position)
	if event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		roaming=true
		yaw-=event.relative.x*.0025
		pitch=clampf(pitch-event.relative.y*.0025,-1.1,.85)
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_4,KEY_5,KEY_6:
				sea_state=event.keycode-KEY_4
				ocean.set_sea_state(sea_state)
			KEY_7,KEY_8,KEY_9:set_light_study(event.keycode-KEY_7+1)
			KEY_0:set_light_study(4)
			KEY_P:set_light_study(0)
			KEY_V:
				shot=3
				reset_view()
			KEY_F1:set_treatment(1)
			KEY_F2:set_treatment(2)
			KEY_F3:set_treatment(0)
			KEY_1,KEY_2,KEY_3:
				shot=event.keycode-KEY_1
				reset_view()
			KEY_SPACE:
				paused=not paused
				for child in ocean.get_children():
					if child is GPUParticles3D:child.speed_scale=0. if paused else 1.
				if is_instance_valid(buoy):buoy.freeze=paused
				$WindAndSea.stream_paused=paused
				quiet_ambience.stream_paused=paused
			KEY_ESCAPE:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
			KEY_B:toggle_buoy()

func toggle_buoy() -> void:
	if is_instance_valid(buoy):
		buoy.queue_free()
		buoy=null
		return
	var forward:=-eye.global_transform.basis.z
	var spot:=target+Vector2(forward.x,forward.z).normalized()*18.
	var water:=ocean.sample_surface(spot)
	if water.is_empty():return
	var body:=preload("res://addons/foamwave/water/wave_buoy.gd").new()
	body.ocean=ocean
	body.freeze=paused
	body.position=Vector3(spot.x,water.height+.18,spot.y)
	add_child(body)
	buoy=body

func _hit(pixel: Vector2) -> void:
	var origin:=eye.project_ray_origin(pixel)
	var ray:=eye.project_ray_normal(pixel)
	var previous:=origin
	for i in range(1,96):
		var p:=origin+ray*float(i)*.85
		var s:=ocean.sample_surface(Vector2(p.x,p.z))
		if s.is_empty():return
		if p.y<=s.height:
			for j in 5:
				var mid:=(previous+p)*.5
				var sample:=ocean.sample_surface(Vector2(mid.x,mid.z))
				if mid.y>sample.height:previous=mid
				else:p=mid
			ocean.strike_water(Vector2(p.x,p.z),1.3)
			return
		previous=p

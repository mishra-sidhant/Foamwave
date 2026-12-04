class_name FoamwaveOcean extends Node3D

signal print_preset_changed

const HIROSHIGE = preload("res://addons/foamwave/print/presets/hiroshige.tres")
## In Hiroshige appearance, expand this resource to edit the inks and crest carving.
@export var print_preset: FoamwavePrintPreset = HIROSHIGE:
	set(value):
		if print_preset != null and print_preset.changed.is_connected(_on_print_preset_changed):
			print_preset.changed.disconnect(_on_print_preset_changed)
		print_preset = value if value != null else HIROSHIGE
		if is_inside_tree():
			print_preset.changed.connect(_on_print_preset_changed)
		_on_print_preset_changed()

enum Quality { FULL, ECONOMY }
## Selected before entering the tree. Both tiers retain all four spectral bands.
@export var quality:Quality=Quality.FULL

const SPANS := Vector4(1187.,213.,47.,10.9)
const WIND := Vector2(-.84805,-.52992)
const BUBBLES := preload("res://addons/foamwave/water/bubbles.png")
var solver := FoamwaveWaveGenerator.new()
var probes := FoamwaveProbeField.new()
var bands: Array[FoamwaveWaveBand]=[]
var displacement:=Texture2DArrayRD.new()
var slope:=Texture2DArrayRD.new()
var surface:=MeshInstance3D.new()
var material:=ShaderMaterial.new()
var spray:=GPUParticles3D.new()
var photographic:ShaderMaterial
var printed:=ShaderMaterial.new()
var lip_ink:=ShaderMaterial.new()
var lips:=preload("res://addons/foamwave/print/crest_ribbons.gd").new()
enum SeaState { QUIET, ORIGINAL, GALE }
var sea_state:=SeaState.ORIGINAL
var weather_weights:=Vector2.ZERO # Quiet and gale. The remaining weight is the original sea.
var weather_start:=Vector2.ZERO
var weather_target:=Vector2.ZERO
var weather_progress:=1.
var treatment:=0
var clock:=0.
var impacts:=PackedVector4Array()
var active:=false
var splash_material:=StandardMaterial3D.new()

func _on_print_preset_changed() -> void:
	if active and treatment==2:
		print_preset.apply_to(printed,lip_ink)
		print_preset_changed.emit()

func _ready() -> void:
	if not print_preset.changed.is_connected(_on_print_preset_changed):
		print_preset.changed.connect(_on_print_preset_changed)
	if not RenderingServer.get_rendering_device():
		push_error("Storm Ocean requires the Forward+ renderer and a compute-capable GPU.")
		return
	bands=[
		FoamwaveWaveBand.new(SPANS.x,20.8,32.,123.,Vector2(39,20000),1.26,.88,2.0,11.5,Vector2i(1679,563)),
		FoamwaveWaveBand.new(SPANS.y,20.8,36.,123.,Vector2(9.,39.),1.50,.80,3.3,8.4,Vector2i(-67,376)),
		FoamwaveWaveBand.new(SPANS.z,20.8,29.,123.,Vector2(1.85,9.),1.41,.75,2.8,6.1,Vector2i(197,-973)),
		FoamwaveWaveBand.new(SPANS.w,20.8,32.,123.,Vector2(.075,1.85),1.25,.67,2.1,1.65,Vector2i(811,-679))]
	add_child(solver)
	solver.map_size=256 if quality==Quality.ECONOMY else 512
	solver.init_gpu(bands.size())
	displacement.texture_rd_rid=solver.descriptors.displacement_map.rid
	slope.texture_rd_rid=solver.descriptors.normal_map.rid
	probes.configure(solver,SPANS)
	material.shader=preload("res://addons/foamwave/water/surface.gdshader")
	_bind_fields(material)
	material.set_shader_parameter("froth",BUBBLES)
	photographic=material
	printed.shader=preload("res://addons/foamwave/print/water.gdshader")
	printed.set_shader_parameter("quiet_water",weather_weights.x)
	printed.set_shader_parameter("froth",BUBBLES)
	printed.set_shader_parameter("foam_knots",preload("res://addons/foamwave/print/cuts/foam_knots.png"))
	lip_ink.shader=preload("res://addons/foamwave/print/crests.gdshader")
	lip_ink.set_shader_parameter("gale_water",weather_weights.y)
	for layer in [printed,lip_ink]:
		_bind_fields(layer)
		layer.set_shader_parameter("paper_fibre",preload("res://addons/foamwave/print/cuts/paper.png"))
	lips.material_override=lip_ink
	lips.visible=false
	add_child(lips)
	surface.mesh=_mesh()
	surface.material_override=material
	surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	surface.custom_aabb=AABB(Vector3(-5500,-40,-5500),Vector3(11000,80,11000))
	add_child(surface)
	_setup_spray()
	# Seed residual foam before the first displayed frame.
	for i in 9:solver.advance(.22,bands)
	active=true

func _bind_fields(shader: ShaderMaterial) -> void:
	shader.set_shader_parameter("displacement_field",displacement)
	shader.set_shader_parameter("slope_field",slope)
	shader.set_shader_parameter("spans",SPANS)
	shader.set_shader_parameter("wind",WIND)

func _setup_spray() -> void:
	var process_mat:=ShaderMaterial.new()
	process_mat.shader=preload("res://addons/foamwave/water/spindrift.gdshader")
	_bind_fields(process_mat)
	var draw_mat:=ShaderMaterial.new()
	draw_mat.shader=preload("res://addons/foamwave/water/droplets.gdshader")
	var quad:=QuadMesh.new()
	quad.material=draw_mat
	spray.process_material=process_mat
	spray.draw_pass_1=quad
	spray.amount=26624
	spray.lifetime=1.18
	spray.fixed_fps=45
	spray.local_coords=false
	spray.use_fixed_seed=true
	spray.seed=42837
	spray.visibility_aabb=AABB(Vector3(-135,-22,-135),Vector3(270,65,270))
	spray.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(spray)

func set_treatment(mode:int) -> void:
	treatment=clampi(mode,0,2)
	if not active:return
	material=photographic if treatment==0 else printed
	surface.material_override=material
	lips.visible=treatment!=0
	if treatment==2:
		print_preset.apply_to(printed,lip_ink)
	elif treatment==1:
		var colors:=["203e5f","29638d","d4e3d9","faf4e1","30465a"]
		var inks:=["indigo","prussian","pale","reserve","key_ink"]
		for layer in [printed,lip_ink]:
			for i in inks.size():layer.set_shader_parameter(inks[i],Color(colors[i]))
			layer.set_shader_parameter("satta",false)
			layer.set_shader_parameter("woodcut",preload("res://addons/foamwave/print/cuts/kanagawa.png"))
	var drop_material:ShaderMaterial=spray.draw_pass_1.material
	drop_material.set_shader_parameter("treatment",treatment)
	_upload_impacts()
	material.set_shader_parameter("ocean_time",clock)

func set_sea_state(value:int, immediate:=false) -> void:
	sea_state=clampi(value,SeaState.QUIET,SeaState.GALE) as SeaState
	weather_start=weather_weights
	weather_target=Vector2(float(sea_state==SeaState.QUIET),float(sea_state==SeaState.GALE))
	weather_progress=1. if immediate else 0.
	_update_weather(0.)

func _update_weather(delta:float) -> void:
	weather_progress=minf(1.,weather_progress+delta/4.)
	weather_weights=weather_start.lerp(weather_target,smoothstep(0.,1.,weather_progress))
	solver.quiet_weight=weather_weights.x
	solver.gale_weight=weather_weights.y
	if printed.shader:printed.set_shader_parameter("quiet_water",weather_weights.x)
	if lip_ink.shader:lip_ink.set_shader_parameter("gale_water",weather_weights.y)

func _mesh() -> ArrayMesh:
	const R:=176
	const N:=R*2+1
	var coordinates:=PackedFloat32Array()
	for i in range(-R,R+1):
		var f:=absf(float(i)/R)
		coordinates.append(signf(i)*(.27*absf(i)+117.*pow(f,3.)+4100.*pow(f,13.)))
	var points:=PackedVector3Array()
	var indices:=PackedInt32Array()
	points.resize(N*N)
	indices.resize((N-1)*(N-1)*6)
	var j:=0
	for z in N:
		for x in N:
			var a:=z*N+x
			points[a]=Vector3(coordinates[x],0.,coordinates[z])
			if x==N-1 or z==N-1:continue
			indices[j]=a;indices[j+1]=a+1;indices[j+2]=a+N
			indices[j+3]=a+1;indices[j+4]=a+N+1;indices[j+5]=a+N
			j+=6
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_INDEX]=indices
	var grid:=ArrayMesh.new()
	grid.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return grid

func advance(delta: float, center: Vector2) -> void:
	if not active:return
	clock+=delta
	if weather_progress<1.:_update_weather(delta)
	solver.advance(delta,bands)
	probes.request(center,clock)
	surface.position=Vector3(roundf(center.x),0.,roundf(center.y))
	spray.position=surface.position
	lips.position=surface.position
	lip_ink.set_shader_parameter("grid_center",center)
	spray.process_material.set_shader_parameter("ocean_time",clock)
	var had_impacts:=not impacts.is_empty()
	for i in range(impacts.size()-1,-1,-1):
		var impact:=impacts[i]
		impact.z+=delta
		impacts[i]=impact
		if impact.z>5.5:impacts.remove_at(i)
	if had_impacts:_upload_impacts()
	material.set_shader_parameter("ocean_time",clock)

func _upload_impacts() -> void:
	var upload:=impacts.duplicate()
	upload.resize(8)
	for layer in [material,lip_ink]:
		layer.set_shader_parameter("impacts",upload)
		layer.set_shader_parameter("impact_count",impacts.size())

func sample_surface(world_xz: Vector2) -> Dictionary:
	var state:=probes.sample_surface(world_xz,clock)
	if state.is_empty():return state
	var gradient:=Vector2(-state.normal.x,-state.normal.z)/maxf(.001,state.normal.y)
	for hit in impacts:
		var v:=world_xz-Vector2(hit.x,hit.y)
		var r:=maxf(.02,v.length())
		var t:=hit.z
		var front:=r-4.7*t
		var width:=1.1+t*.40
		var phase:=2.1*r-8.6*t
		var a:=hit.w*exp(-front*front/(width*width)-.46*t)/(1.+.16*r)
		state.height+=a*sin(phase)
		gradient+=v/r*a*(2.1*cos(phase)+sin(phase)*(-2.*front/(width*width)-.16/(1.+.16*r)))
		var envelope_rate:=9.4*front/(width*width)+.8*front*front/pow(width,3.)-.46
		state.vertical_velocity+=a*(envelope_rate*sin(phase)-8.6*cos(phase))
	state.normal=Vector3(-gradient.x,1.,-gradient.y).normalized()
	return state

func set_splash_color(value:Color) -> void:
	splash_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	splash_material.albedo_color=value

func strike_water(world_xz: Vector2, strength:=1.) -> bool:
	var sample:=sample_surface(world_xz)
	if sample.is_empty():return false
	strength=clampf(strength,.1,2.)
	if impacts.size()==8:impacts.remove_at(0)
	impacts.append(Vector4(world_xz.x,world_xz.y,0.,strength))
	var burst:=GPUParticles3D.new()
	var motion:=ParticleProcessMaterial.new()
	motion.direction=Vector3(WIND.x*.28,1.,WIND.y*.28)
	motion.spread=59.
	motion.initial_velocity_min=1.5*strength
	motion.initial_velocity_max=5.6*strength
	motion.gravity=Vector3(WIND.x*2.,-9.81,WIND.y*2.)
	motion.scale_min=.018
	motion.scale_max=.065
	var drops:=SphereMesh.new()
	drops.radial_segments=5
	drops.rings=2
	var wet:=StandardMaterial3D.new()
	wet.albedo_color=Color(.61,.71,.73)
	wet.roughness=.27
	if treatment!=0:
		wet=splash_material
	drops.material=wet
	burst.draw_pass_1=drops
	burst.process_material=motion
	burst.amount=68
	burst.one_shot=true
	burst.explosiveness=.98
	burst.lifetime=1.45
	burst.finished.connect(burst.queue_free)
	add_child(burst)
	burst.global_position=Vector3(world_xz.x,sample.height,world_xz.y)
	burst.emitting=true
	return true

func _exit_tree() -> void:
	if print_preset.changed.is_connected(_on_print_preset_changed):
		print_preset.changed.disconnect(_on_print_preset_changed)
	active=false
	probes.enabled=false
	displacement.texture_rd_rid=RID()
	slope.texture_rd_rid=RID()

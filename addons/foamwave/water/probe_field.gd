class_name FoamwaveProbeField extends RefCounted

const SIZE := 64
const SPACING := 2.0
var generator: FoamwaveWaveGenerator
var output: FoamwaveRenderContext.Descriptor
var dispatch: Callable
var spans: Vector4
var pending := false
var origin := Vector2.ZERO
var timestamp := -100.0
var data := PackedFloat32Array()
var last_data := PackedFloat32Array()
var last_origin := Vector2.ZERO
var last_timestamp := -100.0
var enabled := true

func configure(solver: FoamwaveWaveGenerator, lengths: Vector4) -> void:
	generator=solver
	spans=lengths
	var context:=generator.context
	var shader:=context.load_shader(preload("res://addons/foamwave/fft/probes.glsl"))
	output=context.create_storage_buffer(SIZE*SIZE*16)
	var bindings:=context.create_descriptor_set([solver.descriptors.displacement_map,solver.descriptors.normal_map,output],shader)
	dispatch=context.create_pipeline([SIZE/8,SIZE/8,1],[bindings],shader)

func request(center: Vector2, time: float) -> void:
	if pending or not enabled or time-timestamp<.065:return
	var corner:=center.snapped(Vector2.ONE*SPACING)-Vector2.ONE*(SPACING*SIZE*.5)
	var context:=generator.context
	var list:=context.compute_list_begin()
	dispatch.call(context,list,FoamwaveRenderContext.create_push_constant([corner.x,corner.y,SPACING,SIZE,spans.x,spans.y,spans.z,spans.w]))
	context.compute_list_end()
	pending=true
	var err:=context.device.buffer_get_data_async(output.rid,_receive.bind(corner,time))
	if err!=OK:pending=false

func _receive(bytes: PackedByteArray, corner: Vector2, time: float) -> void:
	pending=false
	if not enabled or bytes.size()!=SIZE*SIZE*16:return
	last_data=data
	last_origin=origin
	last_timestamp=timestamp
	data=bytes.to_float32_array()
	origin=corner
	timestamp=time

func _value(values: PackedFloat32Array, index: int) -> Vector4:
	var i:=index*4
	return Vector4(values[i],values[i+1],values[i+2],values[i+3])

func _sample(values: PackedFloat32Array, corner: Vector2, p: Vector2) -> Vector4:
	var uv:=(p-corner)/SPACING
	var a:=Vector2i(uv.floor())
	var f:=uv-Vector2(a)
	var i:=a.y*SIZE+a.x
	return _value(values,i).lerp(_value(values,i+1),f.x).lerp(_value(values,i+SIZE).lerp(_value(values,i+SIZE+1),f.x),f.y)

func _inside(corner: Vector2, p: Vector2) -> bool:
	return Rect2(corner,Vector2.ONE*((SIZE-1)*SPACING)).has_point(p)

func sample_surface(p: Vector2, now: float) -> Dictionary:
	if data.is_empty() or not _inside(origin,p):return {}
	var v:=_sample(data,origin,p)
	var speed:=0.
	if last_timestamp>=0 and not last_data.is_empty() and _inside(last_origin,p):
		speed=clampf((v.x-_sample(last_data,last_origin,p).x)/maxf(.001,timestamp-last_timestamp),-12.,12.)
	return {"height":v.x+speed*clampf(now-timestamp,0.,.1),"normal":Vector3(-v.y,1,-v.z).normalized(),"vertical_velocity":speed,"foam":v.w,"sample_age":now-timestamp}

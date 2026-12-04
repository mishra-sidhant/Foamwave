class_name FoamwaveWaveGenerator extends Node
## Handles the compute pipeline for wave spectra generation/FFT.

const G := 9.81
const DEPTH := 180.0

var map_size : int
var context : FoamwaveRenderContext
var pipelines : Dictionary
var descriptors : Dictionary

var step_seconds := 0.0
# Normal, quiet and gale spectra use common random phases to allow continuous transitions.
var history_phase:=0
var unpack_phases:Array[Callable]=[]
var first_band:=FoamwaveRenderContext.create_push_constant([0])
var quiet_weight:=0.
var gale_weight:=0.


func init_gpu(num_cascades : int) -> void:
	# --- DEVICE/SHADER CREATION ---
	if not context: context = FoamwaveRenderContext.create(RenderingServer.get_rendering_device())
	var spectrum_compute_shader := context.load_shader(preload('res://addons/foamwave/fft/spectrum_compute.glsl'))
	var fft_butterfly_shader := context.load_shader(preload('res://addons/foamwave/fft/fft_butterfly.glsl'))
	var spectrum_modulate_shader := context.load_shader(preload('res://addons/foamwave/fft/spectrum_modulate.glsl'))
	var fft_compute_shader := context.load_shader(preload('res://addons/foamwave/fft/fft_compute.glsl'))
	var transpose_shader := context.load_shader(preload('res://addons/foamwave/fft/transpose.glsl'))
	var fft_unpack_shader := context.load_shader(preload('res://addons/foamwave/fft/fft_unpack.glsl'))

	# --- DESCRIPTOR PREPARATION ---
	var dims := Vector2i(map_size, map_size)
	var num_fft_stages := int(log(map_size) / log(2))

	descriptors[&'spectrum'] = context.create_texture(dims, RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT, num_cascades*3)
	descriptors[&'butterfly_factors'] = context.create_storage_buffer(num_fft_stages*map_size * 4 * 4)         # Size: (#FFT stages * map size * sizeof(vec4))
	descriptors[&'fft_buffer'] = context.create_storage_buffer(num_cascades * map_size*map_size * 4*2 * 2 * 4) # Size: (map size^2 * 4 FFTs * 2 temp buffers (for Stockham FFT) * sizeof(vec2))
	descriptors[&'displacement_map'] = context.create_texture(dims, RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT, num_cascades)
	descriptors[&'normal_map'] = context.create_texture(dims, RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT, num_cascades)

	var histories:Array=[]
	for i in 2:
		var foam:=context.create_texture(dims,RenderingDevice.DATA_FORMAT_R16_SFLOAT,RenderingDevice.TEXTURE_USAGE_STORAGE_BIT|RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT,num_cascades)
		context.device.texture_clear(foam.rid,Color(0.,0.,0.,0.),0,1,0,num_cascades)
		histories.append(foam)
	context.device.texture_clear(descriptors.normal_map.rid,Color(0.,0.,0.,0.),0,1,0,num_cascades)
	context.device.texture_clear(descriptors.displacement_map.rid,Color(0.,0.,0.,0.),0,1,0,num_cascades)
	var spectrum_set := context.create_descriptor_set([descriptors[&'spectrum']], spectrum_compute_shader, 0)
	var fft_butterfly_set := context.create_descriptor_set([descriptors[&'butterfly_factors']], fft_butterfly_shader, 0)
	var fft_compute_set := context.create_descriptor_set([descriptors[&'butterfly_factors'], descriptors[&'fft_buffer']], fft_compute_shader, 0)
	var read_spectrum := context.create_descriptor_set([descriptors.spectrum], spectrum_modulate_shader, 0)
	var read_fft := context.create_descriptor_set([descriptors.fft_buffer], fft_unpack_shader, 1)
	var fft_buffer_set := context.create_descriptor_set([descriptors[&'fft_buffer']], spectrum_modulate_shader, 1)
	for i in 2:
		var unpack_set:=context.create_descriptor_set([descriptors.displacement_map,descriptors.normal_map,histories[i],histories[1-i]],fft_unpack_shader,0)
		unpack_phases.append(context.create_pipeline([map_size/16,map_size/16,1],[unpack_set,read_fft],fft_unpack_shader))

	# --- COMPUTE PIPELINE CREATION ---
	pipelines[&'spectrum_compute'] = context.create_pipeline([map_size/16, map_size/16, 1], [spectrum_set], spectrum_compute_shader)
	pipelines[&'spectrum_modulate'] = context.create_pipeline([map_size/16, map_size/16, 1], [read_spectrum, fft_buffer_set], spectrum_modulate_shader)
	pipelines[&'fft_butterfly'] = context.create_pipeline([map_size/2/64, num_fft_stages, 1], [fft_butterfly_set], fft_butterfly_shader)
	pipelines[&'fft_compute'] = context.create_pipeline([1, map_size, 4*num_cascades], [fft_compute_set], fft_compute_shader)
	pipelines[&'transpose'] = context.create_pipeline([map_size/32, map_size/32, 4*num_cascades], [fft_compute_set], transpose_shader)

	# We only need to generate butterfly factors once for each map_size.
	var compute_list := context.compute_list_begin()
	pipelines[&'fft_butterfly'].call(context, compute_list)
	context.compute_list_end()

func _seed(list:int, band:FoamwaveWaveBand, layer:int, speed:float, fetch_km:float, heading:float, spread:float, amplitude:float) -> void:
	var alpha:=JONSWAP_alpha(speed,fetch_km*1000.)
	var omega:=JONSWAP_peak_angular_frequency(speed,fetch_km*1000.)
	var values:=[band.spectrum_seed.x,band.spectrum_seed.y,band.tile_length.x,band.tile_length.y,
		alpha,omega,speed,deg_to_rad(heading),DEPTH,band.swell,band.detail,spread,layer,band.low_k,band.high_k,amplitude]
	pipelines.spectrum_compute.call(context,list,FoamwaveRenderContext.create_push_constant(values))

func _seed_weather(list:int, band:FoamwaveWaveBand, index:int, count:int) -> void:
	_seed(list,band,index,band.wind_speed,band.fetch_length,band.wind_direction,band.spread,1.)
	# Even sheltered water carries a little long-period swell from the open sea.
	if index==0:
		_seed(list,band,index+count,band.wind_speed,band.fetch_length,band.wind_direction,band.spread,.070)
	else:
		_seed(list,band,index+count,4.6,9.,band.wind_direction,band.spread+.10,.55)
	var turn:=float(index)*4.5
	_seed(list,band,index+2*count,31.,265.,band.wind_direction+turn,band.spread+.06,1.)
	band.should_generate_spectrum=false

func advance(delta:float,bands:Array[FoamwaveWaveBand]) -> void:
	step_seconds=delta
	var count:=bands.size()
	var list:=context.compute_list_begin()
	for i in count:
		var band:=bands[i]
		band.time+=delta
		if band.should_generate_spectrum:_seed_weather(list,band,i,count)
		var chop:=band.chop*(1.-.38*quiet_weight+.055*gale_weight)
		var modulation:=[band.tile_length.x,band.tile_length.y,DEPTH,band.time,i,chop,quiet_weight,gale_weight,count]
		pipelines.spectrum_modulate.call(context,list,FoamwaveRenderContext.create_push_constant(modulation))
	# Independent band/spectrum pairs occupy separate Z workgroups in each FFT pass.
	pipelines.fft_compute.call(context,list,first_band)
	pipelines.transpose.call(context,list,first_band)
	context.compute_list_add_barrier(list)
	pipelines.fft_compute.call(context,list,first_band)
	for i in count:
		var band:=bands[i]
		var drift:=Vector2(-.84805,-.52992)*.74*delta*float(map_size)/band.tile_length.x
		drift*=1.-.82*quiet_weight+.40*gale_weight
		var threshold:=band.whitecap-.32*quiet_weight-.035*gale_weight
		band.foam_grow_rate=delta*band.production*(1.-.91*quiet_weight)
		band.foam_decay_rate=delta/band.persistence*(1.+4.*quiet_weight)
		unpack_phases[history_phase].call(context,list,FoamwaveRenderContext.create_push_constant([i,threshold,band.foam_grow_rate,band.foam_decay_rate,delta,drift.x,drift.y]))
	history_phase=1-history_phase
	context.compute_list_end()

func _notification(what):
	if what == NOTIFICATION_PREDELETE:
		if context: context.free()

# Source: https://wikiwaves.org/Ocean-Wave_Spectra#JONSWAP_Spectrum
static func JONSWAP_alpha(wind_speed:=20.0, fetch_length:=550e3) -> float:
	return 0.076 * pow(wind_speed**2 / (fetch_length*G), 0.22)

# Source: https://wikiwaves.org/Ocean-Wave_Spectra#JONSWAP_Spectrum
static func JONSWAP_peak_angular_frequency(wind_speed:=20.0, fetch_length:=550e3) -> float:
	return 22.0 * pow(G*G / (wind_speed*fetch_length), 1.0/3.0)

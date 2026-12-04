class_name FoamwaveWaveBand extends RefCounted

var tile_length: Vector2
var spectrum_seed: Vector2i
var wind_speed: float
var wind_direction: float
var fetch_length: float
var low_k: float
var high_k: float
var chop: float
var whitecap: float
var production: float
var persistence: float
var swell := 0.92
var detail := 1.0
var spread := 0.10
var time := 138.0
var should_generate_spectrum := true
var foam_grow_rate := 0.0
var foam_decay_rate := 0.0

func _init(length_m: float, wind: float, heading: float, fetch_km: float, wavelengths: Vector2, steepness: float, threshold: float, source: float, lifetime: float, seed_pair: Vector2i) -> void:
	tile_length = Vector2.ONE * length_m
	wind_speed = wind
	wind_direction = heading
	fetch_length = fetch_km
	low_k = TAU / wavelengths.y
	high_k = TAU / wavelengths.x
	chop = steepness
	whitecap = threshold
	production = source
	persistence = lifetime
	spectrum_seed = seed_pair

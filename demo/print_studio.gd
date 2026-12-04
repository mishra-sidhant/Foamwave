extends "res://demo/storm.gd"
## F6 runs this proof beside the editor. Saving the active .tres refreshes the inks.
@export var studio_preset: FoamwavePrintPreset = FoamwaveOcean.HIROSHIGE
const CELADON = preload("res://addons/foamwave/print/presets/celadon.tres")
const VERMILION = preload("res://addons/foamwave/print/presets/vermilion.tres")
var watched_path := ""
var last_digest := ""

func _ready() -> void:
	ocean.print_preset = studio_preset
	super._ready()
	if OS.has_feature("editor"):
		var timer := Timer.new()
		timer.wait_time = 0.5
		add_child(timer)
		timer.timeout.connect(_reload_saved_print)
		_reload_saved_print()
		timer.start()

func _input(event: InputEvent) -> void:
	super._input(event)
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_BRACKETLEFT: ocean.print_preset = CELADON
			KEY_BRACKETRIGHT: ocean.print_preset = VERMILION
			KEY_BACKSLASH: ocean.print_preset = studio_preset

func _reload_saved_print() -> void:
	var path := ocean.print_preset.resource_path
	if not path.ends_with(".tres") or not FileAccess.file_exists(path):
		watched_path = ""
		return
	var digest := FileAccess.get_md5(path)
	if digest.is_empty():
		return
	if path == watched_path and digest == last_digest:
		return
	# A .tres omits values equal to the script defaults. Read a fresh instance
	# so restoring an Inspector default also resets the running proof.
	var saved := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as FoamwavePrintPreset
	if saved == null:
		return
	var current: FoamwavePrintPreset = ocean.print_preset
	for field: Dictionary in saved.get_property_list():
		if field.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and field.usage & PROPERTY_USAGE_STORAGE:
			current.set(field.name, saved.get(field.name))
	current.resource_name = saved.resource_name
	watched_path = path
	last_digest = digest

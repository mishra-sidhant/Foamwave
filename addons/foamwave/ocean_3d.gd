class_name FoamwaveOcean3D extends FoamwaveOcean
## Drop-in ocean. Follow the viewport camera or a boat assigned as the anchor.
@export var follow_target:Node3D
@export_enum("Photographic","Hokusai","Hiroshige") var appearance:int=2:
	set(value):
		appearance=clampi(value,0,2)
		if active:
			set_treatment(appearance)
			_apply_light()
@export_enum("Quiet","Original","Gale") var weather:int=1:
	set(value):
		weather=clampi(value,0,2)
		if active:set_sea_state(weather)
@export_enum("Paper proof","Dawn","Midday","Late sun","Moonlight") var print_light:int=0:
	set(value):
		print_light=clampi(value,0,4)
		if active:_apply_light()

func _ready() -> void:
	set_sea_state(weather,true)
	super._ready()
	if active:
		print_preset_changed.connect(_apply_light)
		set_treatment(appearance)
		_apply_light()

func _apply_light() -> void:
	preload("res://addons/foamwave/print/daylight.gd").apply_water(self,print_light)

func _process(delta:float) -> void:
	var anchor:=follow_target if is_instance_valid(follow_target) else get_viewport().get_camera_3d()
	if anchor:
		var point:=anchor.global_position
		advance(minf(delta,.09),Vector2(point.x,point.z))

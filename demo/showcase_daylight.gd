extends RefCounted

const PrintLight=preload("res://addons/foamwave/print/daylight.gd")

static func apply(scene:Node3D,index:int) -> void:
	PrintLight.apply_water(scene.ocean,index)
	var lit:bool=index>0 and scene.treatment==2
	scene.sky_ink.set_shader_parameter("use_daylight",lit)
	var contour:ShaderMaterial=scene.keyblock.material_override
	var sun:DirectionalLight3D=scene.get_node("FilteredSun")
	if not lit:
		sun.transform=scene.original_sun_transform
		sun.light_color=scene.original_sun_color
		sun.light_energy=scene.original_sun_energy
		contour.set_shader_parameter("ink",null)
		return
	var setup:Dictionary=PrintLight.SETUPS[index-1]
	var direction:Vector3=setup.ray.normalized()
	scene.sky_ink.set_shader_parameter("to_light",direction)
	scene.sky_ink.set_shader_parameter("horizon_color",Color(setup.horizon))
	scene.sky_ink.set_shader_parameter("middle_color",Color(setup.middle))
	scene.sky_ink.set_shader_parameter("zenith_color",Color(setup.top))
	scene.sky_ink.set_shader_parameter("disk_color",Color(setup.disk))
	scene.sky_ink.set_shader_parameter("disk_radius",setup.radius)
	contour.set_shader_parameter("ink",Color("203b4b")*Color(setup.shade))
	sun.look_at(sun.global_position-direction,Vector3.UP)
	sun.light_color=Color(setup.light)
	sun.light_energy=setup.energy

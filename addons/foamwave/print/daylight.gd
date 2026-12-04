extends RefCounted
## Ink exposures for Satta. Directions point from the surface toward the source.
## Dawn is behind the wide camera; the low western sun and moon cross its view.
const SETUPS := [
	{"ray":Vector3(.96,.14,-.26), "shade":"a4a9cb", "light":"ffe0bd", "gleam":"ffdfb1", "strength":.50,
	 "horizon":"d6b7a4", "middle":"efcbbe", "top":"899ab7", "disk":"fff0cf", "radius":.018, "energy":.63},
	{"ray":Vector3(-.23,.91,-.34), "shade":"b4cada", "light":"fff7df", "gleam":"cdece8", "strength":.40,
	 "horizon":"a8c5bb", "middle":"dce8d6", "top":"689eaf", "disk":"fff7d9", "radius":.014, "energy":1.04},
	{"ray":Vector3(-.96,.129,.27), "shade":"a1adc2", "light":"ffcb93", "gleam":"f6cc83", "strength":.69,
	 "horizon":"d59f76", "middle":"efa777", "top":"9b8196", "disk":"ffe1a4", "radius":.021, "energy":.74},
	{"ray":Vector3(-.53,.184,.84), "shade":"536d93", "light":"9bb6cf", "gleam":"c1d9df", "strength":.68,
	 "horizon":"48677a", "middle":"385575", "top":"1d2c4d", "disk":"e9ead4", "radius":.020, "energy":.22}
]

static func apply_water(ocean:FoamwaveOcean, index:int) -> void:
	if not ocean.active:return
	var lit:=index>0 and index<=SETUPS.size() and ocean.treatment==2
	var drop:ShaderMaterial=ocean.spray.draw_pass_1.material
	for material:ShaderMaterial in [ocean.printed,ocean.lip_ink]:
		material.set_shader_parameter("use_daylight",lit)
	if not lit:
		if ocean.treatment==2:
			var preset:=ocean.print_preset
			drop.set_shader_parameter("hiro",FoamwavePrintPreset.tint(Color(.92,.88,.76),preset.paper,Color("eae1c2")))
			drop.set_shader_parameter("shadow",FoamwavePrintPreset.tint(Color(.53,.65,.64),preset.pale_wash,Color("91afa8")))
			ocean.set_splash_color(preset.paper)
		else:
			drop.set_shader_parameter("hiro",null)
			drop.set_shader_parameter("shadow",null)
			ocean.set_splash_color(Color("faf4e1") if ocean.treatment==1 else Color("eae1c2"))
		return
	var setup:Dictionary=SETUPS[index-1]
	var direction:Vector3=setup.ray.normalized()
	var shade:=Color(setup.shade)
	var light:=Color(setup.light)
	for material:ShaderMaterial in [ocean.printed,ocean.lip_ink]:
		material.set_shader_parameter("to_light",direction)
		material.set_shader_parameter("shade_paper",shade)
		material.set_shader_parameter("lit_paper",light)
	ocean.printed.set_shader_parameter("glint_pigment",Color(setup.gleam))
	ocean.printed.set_shader_parameter("glint_strength",setup.strength)
	var spray_color:=ocean.print_preset.paper*shade.lerp(light,.72)
	drop.set_shader_parameter("hiro",spray_color)
	drop.set_shader_parameter("shadow",FoamwavePrintPreset.tint(Color("869fa0"),ocean.print_preset.pale_wash,Color("91afa8"))*shade)
	ocean.set_splash_color(spray_color)

extends SceneTree
## Exercise native resource serialization, edits on a frozen wave and the Studio file watcher.
const CELADON = preload("res://addons/foamwave/print/presets/celadon.tres")
const VERMILION = preload("res://addons/foamwave/print/presets/vermilion.tres")

func _initialize() -> void:
	call_deferred("_check")

func _picture(view: SubViewport) -> PackedByteArray:
	for i in 2:
		await process_frame
		await RenderingServer.frame_post_draw
	return view.get_texture().get_image().get_data()

func _check() -> void:
	var path := "user://print-test-%d.tres" % Time.get_ticks_usec()
	var scene_path := path.get_basename() + ".tscn"
	var artist: FoamwavePrintPreset = CELADON.duplicate()
	var controls := PackedStringArray()
	for field: Dictionary in artist.get_property_list():
		if field.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and field.usage & PROPERTY_USAGE_EDITOR and field.usage & PROPERTY_USAGE_STORAGE:
			controls.append(field.name)
	if controls.size() != 10:
		push_error("Expected ten editable, serializable print controls");quit(15);return
	artist.resource_name = "Artist proof"
	if ResourceSaver.save(artist,path)!=OK:quit(2);return
	var saved := ResourceLoader.load(path) as FoamwavePrintPreset
	if not saved or saved.paper!=CELADON.paper or saved.crest_height!=CELADON.crest_height:
		push_error("Saved print failed to reopen");quit(3);return
	var instance: FoamwaveOcean3D = preload("res://addons/foamwave/ocean.tscn").instantiate()
	instance.print_preset=saved
	var packed:=PackedScene.new()
	if packed.pack(instance)!=OK or ResourceSaver.save(packed,scene_path)!=OK:quit(4);return
	instance.free()
	var reopened: FoamwaveOcean3D = (ResourceLoader.load(scene_path) as PackedScene).instantiate()
	if reopened.print_preset.resource_path!=path:quit(5);return
	reopened.free()

	var view:=SubViewport.new()
	view.size=Vector2i(960,540)
	view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var studio=preload("res://demo/print_studio.tscn").instantiate()
	studio.studio_preset=saved
	view.add_child(studio)
	studio.set_process(false)
	var sea:FoamwaveOcean=studio.ocean
	sea.spray.visible=false
	studio.eye.position=Vector3(5.,4.6,12.)
	studio.eye.rotation=Vector3(-.14,2.24,0.)
	for i in 84:
		sea.advance(1./30.,Vector2(5.,12.))
		await process_frame
		await RenderingServer.frame_post_draw
	var clock:=sea.clock
	var displacement:=sea.displacement.texture_rd_rid
	var foam:=sea.slope.texture_rd_rid
	var reference:=await _picture(view)
	for property: String in controls:
		var old:Variant=saved.get(property)
		saved.set(property,VERMILION.get(property))
		if (await _picture(view))==reference:
			push_error("Invisible control: "+property);quit(6);return
		saved.set(property,old)
		if (await _picture(view))!=reference:
			push_error("Reset failed: "+property);quit(7);return

	# Save over the file from a separate Resource as the Local Inspector would.
	artist.line_weight=1.92
	artist.paper=Color("ebbc65")
	if ResourceSaver.save(artist,path)!=OK:quit(8);return
	studio._reload_saved_print()
	if not is_equal_approx(sea.print_preset.line_weight,1.92) or sea.printed.get_shader_parameter("reserve")!=artist.paper:
		push_error("Saving the .tres failed to refresh the running proof");quit(9);return
	artist.line_weight=1.0
	if ResourceSaver.save(artist,path)!=OK:quit(10);return
	studio._reload_saved_print()
	if not is_equal_approx(sea.print_preset.line_weight,1.0):quit(11);return
	studio.set_light_study(4)
	sea.print_preset=VERMILION
	if not bool(sea.printed.get_shader_parameter("use_daylight")) or sea.splash_material.albedo_color==VERMILION.paper:
		push_error("Preset switch lost the active moonlight exposure");quit(12);return
	saved.line_weight=1.23
	if not is_equal_approx(sea.printed.get_shader_parameter("line_weight"),VERMILION.line_weight):
		push_error("Detached resource still affects water");quit(13);return
	for mode in [1,0,2]:
		studio.set_treatment(mode)
	sea.print_preset=null
	if sea.print_preset!=FoamwaveOcean.HIROSHIGE or sea.clock!=clock or sea.displacement.texture_rd_rid!=displacement or sea.slope.texture_rd_rid!=foam:
		push_error("Clearing the look lost the base print or simulation");quit(14);return
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(scene_path)
	print("PRINT_PRESETS_OK save, reopen, scene reference, all ten Inspector controls change rendered pixels, reset, reload from disk, moonlight and retained wave state")
	quit()

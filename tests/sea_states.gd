extends SceneTree
## Measure the same 3 km square at the same wave phase in each preset.
func _initialize() -> void:
	call_deferred("_check")

func _height(image:Image, parcel:Vector2, span:float) -> float:
	var n:=image.get_width()
	var p:=parcel*(n/span)-Vector2(.5,.5)
	var lo:=Vector2i(floori(p.x),floori(p.y))
	var f:=p-p.floor()
	var x:=posmod(lo.x,n)
	var y:=posmod(lo.y,n)
	var x1:=(x+1)%n
	var y1:=(y+1)%n
	return lerpf(lerpf(image.get_pixel(x,y).g,image.get_pixel(x1,y).g,f.x),
		lerpf(image.get_pixel(x,y1).g,image.get_pixel(x1,y1).g,f.x),f.y)

func _check() -> void:
	var heights:=PackedFloat64Array()
	for mode in 3:
		var sea=preload("res://demo/storm.tscn").instantiate()
		sea.treatment=2
		sea.sea_state=mode
		if OS.get_cmdline_user_args().has("--economy"):sea.get_node("Ocean").quality=FoamwaveOcean.Quality.ECONOMY
		root.add_child(sea)
		sea.set_process(false)
		for i in 96:
			sea.ocean.advance(1./30.,Vector2(5.,12.))
			await process_frame
			await RenderingServer.frame_post_draw
		var fields:Array[Image]=[]
		var rd:=RenderingServer.get_rendering_device()
		for b in 4:
			var bytes:=rd.texture_get_data(sea.ocean.solver.descriptors.displacement_map.rid,b)
			fields.append(Image.create_from_data(sea.ocean.solver.map_size,sea.ocean.solver.map_size,false,Image.FORMAT_RGBAH,bytes))
		var total:=0.
		var squares:=0.
		for z in 128:
			for x in 128:
				var p:=Vector2(x*23.71+sin(z)*4.2,z*23.41+cos(x)*4.8)
				var h:=0.
				for b in 4:h+=_height(fields[b],p,FoamwaveOcean.SPANS[b])
				total+=h
				squares+=h*h
		var hs:=4.*sqrt(squares/16384.-pow(total/16384.,2.))
		heights.append(hs)
		print("HIROSHIGE_HS state=",mode," metres=",hs)
		if mode==2:
			# Interrupt a crossfade with the actual keyboard controls.
			var binding:RID=sea.ocean.displacement.texture_rd_rid
			for key in [KEY_4,KEY_5]:
				var event:=InputEventKey.new()
				event.pressed=true
				event.keycode=key
				var weights:Vector2=sea.ocean.weather_weights
				sea._input(event)
				if sea.ocean.weather_weights!=weights:
					push_error("Sea state jumped when selecting a new target");quit(3);return
				for i in (28 if key==KEY_4 else 130):
					sea.ocean.advance(1./30.,Vector2(5.,12.))
					await process_frame
					await RenderingServer.frame_post_draw
			if not sea.ocean.weather_weights.is_zero_approx() or sea.ocean.displacement.texture_rd_rid!=binding:
				push_error("Returning to the original sea failed");quit(4);return
		sea.queue_free()
		await process_frame
	if heights[0]>=1.0 or heights[1]<3.0 or heights[2]<heights[1]*1.45:
		push_error("Sea-state height separation failed");quit(5);return
	print("HIROSHIGE_SEA_STATES_OK")
	quit()

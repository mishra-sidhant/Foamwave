extends MeshInstance3D
## Each strip searches the live wind sea for the ridge passing through its catchment.
const LANE_WIDTH := 14.0
const COLUMN_STEP := 0.5
const DRAW_RADIUS := 80.0
const PEAK_SEARCH := 7.0
# Include the first exterior column so interpolation matches the untrimmed grid.
const HALF_LANES := 6
const SEGMENTS := 5

func _init() -> void:
	var vertices:=PackedVector3Array()
	var uvs:=PackedVector2Array()
	var indices:=PackedInt32Array()
	for lane in range(-HALF_LANES,HALF_LANES+1):
		# The snapped camera cell and ridge search can both move the nearest root
		# toward the camera. Everything beyond this conservative bound has zero ink.
		var near_v:=maxf(0.,absf(lane*LANE_WIDTH)-LANE_WIDTH*.5-PEAK_SEARCH)
		var half_columns:=ceili((sqrt(DRAW_RADIUS*DRAW_RADIUS-near_v*near_v)+COLUMN_STEP*.5)/COLUMN_STEP)+1
		var start:=vertices.size()
		for col in range(-half_columns,half_columns+1):
			for row in SEGMENTS+1:
				var t:=float(row)/SEGMENTS
				vertices.append(Vector3(lane*LANE_WIDTH,0.,col*COLUMN_STEP))
				uvs.append(Vector2(0.,t))
				if col==half_columns or row==SEGMENTS:continue
				var a:=start+(col+half_columns)*(SEGMENTS+1)+row
				var b:=a+SEGMENTS+1
				indices.append_array(PackedInt32Array([a,b,b+1,a,b+1,a+1]))
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=vertices
	data[Mesh.ARRAY_TEX_UV]=uvs
	data[Mesh.ARRAY_INDEX]=indices
	mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	custom_aabb=AABB(Vector3(-175,-22,-175),Vector3(350,55,350))
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

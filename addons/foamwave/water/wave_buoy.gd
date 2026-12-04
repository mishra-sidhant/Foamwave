extends RigidBody3D
## Six waterplane samples resolve heave, roll and pitch on the real FFT field.
## Each column integrates its submerged volume and the drag on its wet portion.
const POINT_AREA:=.61
var ocean:FoamwaveOcean
var wet_steps:=0
var stations:=PackedVector3Array()

func _ready() -> void:
	mass=1530.
	center_of_mass_mode=RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass=Vector3(0.,-.44,0.)
	inertia=Vector3(1240.,1380.,1240.)
	angular_damp=.21
	can_sleep=false
	for i in 6:
		var angle:=TAU*i/6.
		stations.append(Vector3(.78*cos(angle),-.60,.78*sin(angle)))
	_ring(.94,1.06,.80,-.08,Color("#9a4a31"),.40)
	_ring(1.09,1.09,.13,.16,Color("#252a2a"),.19)
	_ring(1.02,.80,.28,.42,Color("#ae5938"),.41)
	_ring(.10,.071,1.50,1.23,Color("#76756a"),.60)
	_ring(.105,.105,.35,1.66,Color("#b7b4a2"),.44)
	_ring(.145,.15,.20,2.04,Color("#cc7e3f"),.36)
	var collision:=CollisionShape3D.new()
	var shape:=CylinderShape3D.new()
	shape.radius=1.
	shape.height=1.07
	collision.shape=shape
	add_child(collision)

func _ring(bottom:float,top:float,h:float,y:float,tint:Color,metal:float)->void:
	var lathe:=CylinderMesh.new()
	lathe.radial_segments=36
	lathe.rings=1
	lathe.bottom_radius=bottom
	lathe.top_radius=top
	lathe.height=h
	var coat:=StandardMaterial3D.new()
	coat.albedo_color=tint
	coat.metallic=metal
	coat.roughness=.38
	lathe.material=coat
	var part:=MeshInstance3D.new()
	part.mesh=lathe
	part.position.y=y
	add_child(part)

func _physics_process(_delta:float)->void:
	var wet:=false
	for station in stations:
		var offset:=global_transform.basis*station
		var p:=global_position+offset
		if FoamwaveFloat3D.apply_at(self,ocean,p,POINT_AREA,1.08):
			wet=true
	if wet:wet_steps+=1
	if global_position.y < -24.:queue_free()

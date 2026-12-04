class_name FoamwaveFloat3D extends Marker3D
## Place under a RigidBody3D at a hull support point. Dimensions use metres.
@export var ocean:FoamwaveOcean
@export var waterplane_area_m2:float=.61
@export var max_immersion_m:float=1.08
@onready var body:=get_parent() as RigidBody3D

func _physics_process(_delta:float) -> void:
	if is_instance_valid(body) and is_instance_valid(ocean):
		apply_at(body,ocean,global_position,waterplane_area_m2,max_immersion_m)

static func apply_at(hull:RigidBody3D, sea:FoamwaveOcean, point:Vector3, area:float, draft:float) -> bool:
	var water:=sea.sample_surface(Vector2(point.x,point.z))
	if water.is_empty():return false
	var depth:=clampf(water.height-point.y,0.,maxf(draft,0.))
	if depth<=0. or area<=0.:return false
	var offset:=point-hull.global_position
	var lever:=offset-hull.global_transform.basis*hull.center_of_mass
	var speed:=hull.linear_velocity+hull.angular_velocity.cross(lever)
	var drift:Vector2=FoamwaveOcean.WIND*(.38+.72*water.height)
	var relative:=Vector3(drift.x,water.vertical_velocity,drift.y)-speed
	var lift:=Vector3.UP*(1025.*9.81*area*depth)
	var drag:=relative*minf(relative.length(),12.)*(.5*1025.*.83*area*minf(depth/.65,1.))
	hull.apply_force(lift+drag,offset)
	return true

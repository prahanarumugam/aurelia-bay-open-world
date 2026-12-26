extends AnimatableBody3D
## Kinematic car: follows the highway loop, or chases the player (police).

var world: Node3D
var kind := "suv"
var index := 0.0
var direction := 1
var chasing := false
var parked := false
var speed := 0.0

func _ready() -> void:
	collision_layer = 4
	collision_mask = 0
	sync_to_physics = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 1.2, 4.4)
	shape.shape = box
	shape.position.y = 0.8
	add_child(shape)
	# Reuse the drivable car's body and wheels as a visual only.
	var donor: Node3D = load("res://scenes/vehicles/%s.tscn" % kind).instantiate()
	var parts := donor.get_children().filter(func(n: Node) -> bool: return n.name == "ChassisVisual" or n is VehicleWheel3D)
	for part: Node3D in parts:
		donor.remove_child(part)
		if part is VehicleWheel3D:
			var holder := Node3D.new()
			holder.transform = part.transform
			for mesh in part.get_children():
				part.remove_child(mesh)
				mesh.owner = null
				holder.add_child(mesh)
			add_child(holder)
			part.free()
		else:
			part.owner = null
			part.position.y += 0.0
			add_child(part)
	donor.free()
	for mesh: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		mesh.visibility_range_end = 110.0 if parked else 220.0
		if parked:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _physics_process(delta: float) -> void:
	if parked:
		set_physics_process(false)
	elif chasing:
		_chase(delta)
	else:
		_follow(delta)

func _blocked(ahead: Vector3) -> bool:
	var target: Node3D = world.actor()
	return target != null and target.global_position.distance_to(global_position + ahead * 6.0) < 4.5

func _follow(delta: float) -> void:
	var points: Array = world.data.roads.highway.points
	var n := points.size()
	var i := int(index) % n
	var a: Vector3 = world.v3(points[i])
	var b: Vector3 = world.v3(points[(i + 1) % n])
	var heading := (b - a).normalized() * direction
	speed = move_toward(speed, 0.0 if _blocked(heading) else 14.0, 18.0 * delta)
	var step := speed * delta / maxf(a.distance_to(b), 0.1)
	index = fposmod(index + step * direction, float(n))
	var t := index - floorf(index)
	var j := int(index) % n
	var from: Vector3 = world.v3(points[j])
	var to: Vector3 = world.v3(points[(j + 1) % n])
	var right := heading.cross(Vector3.UP).normalized()
	global_position = from.lerp(to, t) + right * 3.4 + Vector3.UP * 0.55
	rotation.y = atan2(heading.x, heading.z)

func _chase(delta: float) -> void:
	var goal: Vector3 = world.actor().global_position
	var flat := Vector3(goal.x - global_position.x, 0, goal.z - global_position.z)
	var distance := flat.length()
	speed = move_toward(speed, 24.0 if distance > 6.0 else 0.0, 14.0 * delta)
	if distance > 0.5:
		var dir := flat.normalized()
		var next := global_position + dir * speed * delta
		next.y = maxf(world.ground_height(next), 0.0) + 0.55
		global_position = next
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), 6.0 * delta)

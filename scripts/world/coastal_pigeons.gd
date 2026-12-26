extends MultiMeshInstance3D

# Interactive coastal pigeon flock (adapted from KTM Free World PigeonFlock).
# Birds peck gently near the promenade balustrade and scatter upward/outward
# when the player or any driven vehicle approaches.

const COUNT := 28
const SPOTS := [
	Vector2(-12.0, -11.6),
	Vector2(-3.5, -12.0),
	Vector2(6.5, -11.8),
	Vector2(14.5, -12.1),
	Vector2(-6.0, 12.6),
	Vector2(10.0, 12.4),
]

var _home: PackedVector3Array = PackedVector3Array()
var _pos: PackedVector3Array = PackedVector3Array()
var _vel: PackedVector3Array = PackedVector3Array()
var _yaw: PackedFloat32Array = PackedFloat32Array()
var _phase: PackedFloat32Array = PackedFloat32Array()
var _ready_done := false


func _ready() -> void:
	name = "CoastalPigeons"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = 95.0
	call_deferred("_setup")


func _snap_y(x: float, z: float) -> float:
	var space := get_world_3d().direct_space_state
	if space == null:
		return 0.08
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 25.0, z), Vector3(x, -8.0, z), 1)
	var hit := space.intersect_ray(q)
	if not hit.is_empty() and hit.position.y <= 3.2:
		return hit.position.y
	return 0.08


func _setup() -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.78

	var bm := BoxMesh.new()
	bm.size = Vector3(0.18, 0.14, 0.28)
	bm.material = mat

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = bm
	mm.instance_count = COUNT
	multimesh = mm

	var rng := RandomNumberGenerator.new()
	rng.seed = 202604
	_home.resize(COUNT)
	_pos.resize(COUNT)
	_vel.resize(COUNT)
	_yaw.resize(COUNT)
	_phase.resize(COUNT)

	for i in range(COUNT):
		var c: Vector2 = SPOTS[i % SPOTS.size()]
		var px := c.x + rng.randf_range(-2.2, 2.2)
		var pz := c.y + rng.randf_range(-1.1, 1.1)
		var py := _snap_y(px, pz) + 0.09
		var p := Vector3(px, py, pz)
		_home[i] = p
		_pos[i] = p
		_vel[i] = Vector3.ZERO
		_yaw[i] = rng.randf() * TAU
		_phase[i] = rng.randf() * TAU
		var g := rng.randf_range(0.42, 0.76)
		mm.set_instance_color(i, Color(g, g + 0.01, g + 0.05))
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, _yaw[i]), p))
	_ready_done = true


func _process(delta: float) -> void:
	if not _ready_done or multimesh == null:
		return
	var tracked: Node3D = GameManager.active_vehicle if GameManager.active_vehicle != null else GameManager.player
	var tp := tracked.global_position if tracked != null else Vector3(1e9, 0.0, 1e9)
	if tp.distance_squared_to(Vector3(2.0, tp.y, 0.0)) > 85.0 * 85.0:
		return

	var scatter_radius_sq := 49.0 if GameManager.active_vehicle != null else 28.0
	for i in range(multimesh.instance_count):
		var p := _pos[i]
		var h := _home[i]
		var v := _vel[i]
		var away := p - tp
		away.y = 0.0
		var d2 := away.length_squared()
		if d2 < scatter_radius_sq and d2 > 0.001:
			var push := away.normalized() * 6.8 + Vector3(0.0, 4.4, 0.0)
			v = v.lerp(push, clampf(delta * 5.2, 0.0, 1.0))
			_yaw[i] = atan2(push.x, push.z)
		else:
			var to_home := h - p
			if to_home.length_squared() > 0.04:
				v = v.lerp(to_home.normalized() * minf(to_home.length() * 1.4, 5.2), clampf(delta * 2.1, 0.0, 1.0))
			else:
				v = v.lerp(Vector3.ZERO, clampf(delta * 6.0, 0.0, 1.0))

		p += v * delta
		if p.y < h.y:
			p.y = h.y
			v.y = 0.0
		_pos[i] = p
		_vel[i] = v
		_phase[i] += delta * (15.0 if p.y > h.y + 0.25 else 4.2)
		var peck := sin(_phase[i]) * (0.28 if p.y <= h.y + 0.05 else 0.12)
		var basis := Basis(Vector3.UP, _yaw[i]) * Basis(Vector3.RIGHT, peck)
		multimesh.set_instance_transform(i, Transform3D(basis, p))

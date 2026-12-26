extends Node3D

# Lightweight ambient coastal traffic AI (inspired by KTM Free World road-loop traffic).
# Drives 6 original Blender-built vehicles smoothly around the sunlit boulevard circuit
# with obstacle stopping for the player, driven car, and nearby traffic ahead.

const LOOP_POINTS := [
	Vector2(-113,-3), Vector2(-10,-3), Vector2(-3,4), Vector2(-3,115),
	Vector2(-10,122), Vector2(-113,122), Vector2(-122,113), Vector2(-122,6)
]

const CAR_DEFS := [
	{"path": "res://assets/vehicles/vehicle_suv.glb",            "len": 4.66, "speed": 9.5},
	{"path": "res://assets/vehicles/vehicle_pickup.glb",         "len": 4.78, "speed": 8.4},
	{"path": "res://assets/vehicles/vehicle_vintage_van.glb",    "len": 4.44, "speed": 7.6},
	{"path": "res://assets/vehicles/vehicle_sport_coupe.glb",    "len": 4.48, "speed": 11.2},
	{"path": "res://assets/vehicles/yellow_cab.glb",             "len": 4.72, "speed": 9.0},
	{"path": "res://assets/vehicles/vehicle_police_cruiser.glb", "len": 4.76, "speed": 9.8},
]

const ModelFitScript := preload("res://scripts/systems/model_fit.gd")

var _agents: Array[Dictionary] = []
var _cum_len: PackedFloat32Array = PackedFloat32Array()
var _total_len := 0.0
var _ray_tick := 0


func _ready() -> void:
	name = "Traffic"
	_build_path_lengths()
	call_deferred("_spawn_cars")


func _build_path_lengths() -> void:
	_cum_len.resize(LOOP_POINTS.size())
	_total_len = 0.0
	for i in range(LOOP_POINTS.size()):
		_cum_len[i] = _total_len
		var a: Vector2 = LOOP_POINTS[i]
		var b: Vector2 = LOOP_POINTS[(i + 1) % LOOP_POINTS.size()]
		_total_len += a.distance_to(b)


func _sample_loop(s: float) -> Dictionary:
	var dist := fposmod(s, _total_len)
	for i in range(LOOP_POINTS.size()):
		var a: Vector2 = LOOP_POINTS[i]
		var b: Vector2 = LOOP_POINTS[(i + 1) % LOOP_POINTS.size()]
		var seg_len := a.distance_to(b)
		if dist <= seg_len or i == LOOP_POINTS.size() - 1:
			var t := clampf(dist / maxf(seg_len, 0.001), 0.0, 1.0)
			var pos2 := a.lerp(b, t)
			var dir2 := (b - a).normalized()
			return {"pos": pos2, "dir": dir2}
		dist -= seg_len
	return {"pos": LOOP_POINTS[0], "dir": Vector2(1, 0)}


func _spawn_cars() -> void:
	var spacing := _total_len / float(CAR_DEFS.size())
	for i in range(CAR_DEFS.size()):
		var def: Dictionary = CAR_DEFS[i]
		var path: String = def["path"]
		if not ResourceLoader.exists(path):
			continue
		var packed := load(path) as PackedScene
		if packed == null:
			continue

		var body := AnimatableBody3D.new()
		body.name = "TrafficCar_%d" % i
		body.collision_layer = 4
		body.collision_mask = 15
		body.sync_to_physics = false

		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.92, 1.50, float(def["len"]) * 0.92)
		cs.shape = box
		cs.position.y = 0.78
		body.add_child(cs)

		var visual := packed.instantiate() as Node3D
		body.add_child(visual)
		add_child(body)
		ModelFitScript.fit_by_max_dim(visual, float(def["len"]), 0.02)

		var s := i * spacing + 8.0
		var sample := _sample_loop(s)
		var p2: Vector2 = sample["pos"]
		var d2: Vector2 = sample["dir"]
		var gy := 21.11
		body.global_position = Vector3(p2.x, gy, p2.y)
		body.rotation.y = atan2(d2.x, d2.y)

		_agents.append({
			"node": body,
			"s": s,
			"speed": float(def["speed"]),
			"cur_speed": float(def["speed"]),
			"y": gy,
			"yaw": body.rotation.y,
		})


func _is_blocked(agent: Dictionary, fwd: Vector3) -> bool:
	var node: Node3D = agent["node"]
	var pos := node.global_position
	var obstacles: Array[Node3D] = []
	if GameManager.player != null and GameManager.active_vehicle == null:
		obstacles.append(GameManager.player)
	if GameManager.active_vehicle != null:
		obstacles.append(GameManager.active_vehicle)
	for other in _agents:
		var onode: Node3D = other["node"]
		if onode != node:
			obstacles.append(onode)

	for obs in obstacles:
		var delta := obs.global_position - pos
		delta.y = 0.0
		var dist := delta.length()
		if dist < 9.5 and dist > 0.2:
			var forward_dot := fwd.dot(delta / dist)
			if forward_dot > 0.74:
				return true
	return false


func _physics_process(delta: float) -> void:
	if GameManager.is_paused or _agents.is_empty():
		return
	_ray_tick = (_ray_tick + 1) % 3
	for i in range(_agents.size()):
		var a := _agents[i]
		var node: AnimatableBody3D = a["node"]
		var cur_yaw: float = a["yaw"]
		var fwd := Vector3(sin(cur_yaw), 0.0, cos(cur_yaw))
		var target_spd: float = 0.0 if _is_blocked(a, fwd) else float(a["speed"])
		var cur_spd: float = lerpf(float(a["cur_speed"]), target_spd, clampf(delta * 4.5, 0.0, 1.0))
		a["cur_speed"] = cur_spd

		var s := fposmod(float(a["s"]) + cur_spd * delta, _total_len)
		a["s"] = s
		var sample := _sample_loop(s)
		var p2: Vector2 = sample["pos"]
		var d2: Vector2 = sample["dir"]
		var gy: float = a["y"]
		var target_yaw := atan2(d2.x, d2.y)
		cur_yaw = lerp_angle(cur_yaw, target_yaw, clampf(delta * 5.0, 0.0, 1.0))
		a["yaw"] = cur_yaw
		node.global_position = Vector3(p2.x, gy, p2.y)
		node.rotation.y = cur_yaw

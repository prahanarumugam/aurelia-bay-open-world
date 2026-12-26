extends Node3D

const REFRESH_INTERVAL := 0.24
const LOAD_BUDGET := 16
const UNLOAD_MARGIN := 28.0
var cells: Array[Dictionary] = []
var pending := 0.0
var first_update := true


func register(group: Node3D, mesh: Mesh, center: Vector3, poses: Array,
		size: float, begin: float, end: float, shadows: GeometryInstance3D.ShadowCastingSetting) -> void:
	cells.append({
		"group": group,
		"mesh": mesh,
		"center": center,
		"poses": poses,
		"load_radius": (end if end > 0.0 else 355.0) + size * 0.72 + 18.0,
		"begin": begin,
		"end": end,
		"shadows": shadows,
		"instance": null,
	})


func _process(delta: float) -> void:
	pending -= delta
	if pending > 0.0:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	pending = REFRESH_INTERVAL
	var local := to_local(camera.global_position)
	var focus := Vector2(local.x, local.z)
	var waiting: Array[Vector2] = []
	for i in cells.size():
		var cell := cells[i]
		var center: Vector3 = cell["center"]
		var distance := focus.distance_to(Vector2(center.x, center.z))
		var threshold: float = cell["load_radius"]
		if cell["instance"] == null and distance <= threshold:
			waiting.append(Vector2(distance, i))
		elif cell["instance"] != null and distance > threshold + UNLOAD_MARGIN:
			cell["instance"].queue_free()
			cell["instance"] = null
	if waiting.is_empty():
		return
	waiting.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var budget := LOAD_BUDGET
	if first_update:
		budget *= 2
		first_update = false
	for i in mini(budget, waiting.size()):
		_spawn(cells[int(waiting[i].y)])


func _spawn(cell: Dictionary) -> void:
	var center: Vector3 = cell["center"]
	var transforms: Array = cell["poses"]
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = cell["mesh"]
	batch.instance_count = transforms.size()
	for i in transforms.size():
		var pose: Transform3D = transforms[i]
		pose.origin -= center
		batch.set_instance_transform(i, pose)
	var instance := MultiMeshInstance3D.new()
	instance.position = center
	instance.multimesh = batch
	instance.visibility_range_begin = cell["begin"]
	instance.visibility_range_end = cell["end"]
	instance.visibility_range_begin_margin = 3.0 if instance.visibility_range_begin > 0.0 else 0.0
	instance.visibility_range_end_margin = 3.0 if instance.visibility_range_end > 0.0 else 0.0
	instance.cast_shadow = cell["shadows"]
	(cell["group"] as Node3D).add_child(instance)
	cell["instance"] = instance

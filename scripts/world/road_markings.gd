extends Node3D

@export var road_yellow_mat: Material
@export var road_white_mat: Material

func _ready() -> void:
	_build_dashed_line(Vector3(-56, 0.015, 0), Vector3(56, 0.015, 0), 0.18, 3.0, 2.5, road_yellow_mat)
	_build_dashed_line(Vector3(-56, 0.015, -0.35), Vector3(56, 0.015, -0.35), 0.14, 3.0, 2.5, road_yellow_mat)
	_build_dashed_line(Vector3(0, 0.015, -56), Vector3(0, 0.015, 56), 0.18, 3.0, 2.5, road_yellow_mat)
	_build_dashed_line(Vector3(-0.35, 0.015, -56), Vector3(-0.35, 0.015, 56), 0.14, 3.0, 2.5, road_yellow_mat)

	# White lane dividers along boulevard
	for offset in [-4.0, 4.0]:
		_build_dashed_line(Vector3(-56, 0.015, offset), Vector3(-11, 0.015, offset), 0.12, 2.2, 3.0, road_white_mat)
		_build_dashed_line(Vector3(11, 0.015, offset), Vector3(56, 0.015, offset), 0.12, 2.2, 3.0, road_white_mat)
		_build_dashed_line(Vector3(offset, 0.015, -56), Vector3(offset, 0.015, -11), 0.12, 2.2, 3.0, road_white_mat)
		_build_dashed_line(Vector3(offset, 0.015, 11), Vector3(offset, 0.015, 56), 0.12, 2.2, 3.0, road_white_mat)

	# Crosswalks at central intersection
	_build_crosswalk(Vector3(0, 0.016, 9.8), Vector3(1, 0, 0), 14.0, 2.6, 0.5, 0.55)
	_build_crosswalk(Vector3(0, 0.016, -9.8), Vector3(1, 0, 0), 14.0, 2.6, 0.5, 0.55)
	_build_crosswalk(Vector3(9.8, 0.016, 0), Vector3(0, 0, 1), 14.0, 2.6, 0.5, 0.55)
	_build_crosswalk(Vector3(-9.8, 0.016, 0), Vector3(0, 0, 1), 14.0, 2.6, 0.5, 0.55)

func _build_dashed_line(from_pt: Vector3, to_pt: Vector3, width: float, dash_len: float, gap_len: float, mat: Material) -> void:
	if mat == null:
		return
	var dir := to_pt - from_pt
	var total_len := dir.length()
	var n_dir := dir.normalized()
	var step := dash_len + gap_len
	var dist := 0.0
	var yaw := atan2(n_dir.x, n_dir.z)

	var mesh := BoxMesh.new()
	mesh.size = Vector3(width, 0.012, dash_len)
	mesh.material = mat

	var transforms: Array[Transform3D] = []
	while dist + dash_len <= total_len:
		var pos := from_pt + n_dir * (dist + dash_len * 0.5)
		var b := Basis(Vector3.UP, yaw)
		transforms.append(Transform3D(b, pos))
		dist += step

	_spawn_mm(mesh, transforms)

func _build_crosswalk(center: Vector3, axis: Vector3, span: float, depth: float, stripe_w: float, gap: float) -> void:
	if road_white_mat == null:
		return
	var mesh := BoxMesh.new()
	var is_x := absf(axis.x) > 0.5
	mesh.size = Vector3(stripe_w, 0.012, depth) if is_x else Vector3(depth, 0.012, stripe_w)
	mesh.material = road_white_mat

	var step := stripe_w + gap
	var count := int(floor(span / step))
	var start := -span * 0.5 + stripe_w * 0.5
	var transforms: Array[Transform3D] = []
	for i in range(count):
		var offset := start + i * step
		var pos := center + (Vector3(offset, 0, 0) if is_x else Vector3(0, 0, offset))
		transforms.append(Transform3D(Basis.IDENTITY, pos))
	_spawn_mm(mesh, transforms)

func _spawn_mm(mesh: Mesh, transforms: Array[Transform3D]) -> void:
	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

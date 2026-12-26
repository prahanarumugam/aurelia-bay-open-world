extends RefCounted
class_name ModelFit

static func _gather_aabb(node: Node, parent_xform: Transform3D, box: AABB, has_box: bool) -> Dictionary:
	var xf := parent_xform
	if node is Node3D:
		xf = parent_xform * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var mb := mi.mesh.get_aabb()
			var transformed := xf * mb
			if not has_box:
				box = transformed
				has_box = true
			else:
				box = box.merge(transformed)
	for c in node.get_children():
		var res := _gather_aabb(c, xf, box, has_box)
		box = res["box"]
		has_box = res["has"]
	return {"box": box, "has": has_box}

static func fit_by_height(inst: Node3D, target_height: float, ground_y: float = 0.0) -> void:
	var res := _gather_aabb(inst, Transform3D.IDENTITY, AABB(), false)
	if not res["has"]:
		return
	var box: AABB = res["box"]
	if box.size.y < 0.0001:
		return
	var s := target_height / box.size.y
	inst.scale = Vector3.ONE * s
	var center_x := (box.position.x + box.size.x * 0.5) * s
	var center_z := (box.position.z + box.size.z * 0.5) * s
	var min_y := box.position.y * s
	inst.position = Vector3(-center_x, ground_y - min_y, -center_z)

static func fit_by_max_dim(inst: Node3D, target_max: float, ground_y: float = 0.0) -> void:
	var res := _gather_aabb(inst, Transform3D.IDENTITY, AABB(), false)
	if not res["has"]:
		return
	var box: AABB = res["box"]
	var m := maxf(box.size.x, maxf(box.size.y, box.size.z))
	if m < 0.0001:
		return
	var s := target_max / m
	inst.scale = Vector3.ONE * s
	var center_x := (box.position.x + box.size.x * 0.5) * s
	var center_z := (box.position.z + box.size.z * 0.5) * s
	var min_y := box.position.y * s
	inst.position = Vector3(-center_x, ground_y - min_y, -center_z)

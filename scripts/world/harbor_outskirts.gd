extends RefCounted

const FIT := preload("res://scripts/systems/model_fit.gd")
const WAREHOUSE := preload("res://assets/buildings/building_warehouse.glb")
const HOUSE := preload("res://assets/buildings/building_house_socal.glb")
const COMMERCIAL := preload("res://assets/buildings/building_commercial.glb")
const PARKED_COMPACT := preload("res://assets/defy_assets/cars/fiat_126p.glb")
const PARKED_COUPE := preload("res://assets/defy_assets/cars/porshe.glb")
const BILLBOARD := preload("res://assets/environment/city_detail/harbor_billboard.glb")
const FENCE := preload("res://assets/environment/city_detail/harbor_fence.glb")
const DETAIL := preload("res://scripts/world/harbor_detail.gd")


static func populate(parent: Node3D, core_half: float, edge: float) -> void:
	if edge - core_half < 76.0:
		return
	var outer := Node3D.new()
	outer.name = "OuterDistricts"
	parent.add_child(outer)
	var west_x := -core_half - 49.0
	var east_x := core_half + 43.0
	for i in range(5):
		_place(outer, WAREHOUSE if i != 2 else COMMERCIAL, Vector3(west_x, 0.0, -137.0 + i * 39.5),
			28.0 if i != 2 else 21.0, PI * 0.5)
		_place(outer, HOUSE, Vector3(east_x, 0.0, 58.0 + i * 28.0), 16.0, -PI * 0.5)
	_place(outer, COMMERCIAL, Vector3(58.0, 0.0, -core_half - 39.0), 24.0, PI)
	var positions := [Vector2(65.0, -8.7), Vector2(74.3, -8.7), Vector2(86.7, -8.7),
		Vector2(96.0, 8.7), Vector2(102.2, 8.7)]
	for i in positions.size():
		var pos: Vector2 = positions[i]
		var compact := i % 2 == 0
		_place(outer, PARKED_COMPACT if compact else PARKED_COUPE,
			Vector3(pos.x, 0.0, core_half + 48.0 + pos.y), 3.15 if compact else 4.38,
			PI if pos.y > 0.0 else 0.0, 1.1)
	_add_parking_details(outer, core_half)


static func _add_parking_details(parent: Node3D, core_half: float) -> void:
	var billboard := BILLBOARD.instantiate() as Node3D
	billboard.position = Vector3(105.5, 0.0, core_half + 33.0)
	billboard.rotation.y = PI
	parent.add_child(billboard)

	var back_edge := core_half + 61.5
	var panels: Array[Transform3D] = []
	for i in 20:
		panels.append(Transform3D(Basis.IDENTITY, Vector3(59.2 + 2.4 * i, 0.0, back_edge)))
	DETAIL.batch_scene(parent, &"WaterfrontParkingRail", FENCE, panels, 36.0, 0.0, 105.0)
	_box_collider(parent, Vector3(82, 0.63, back_edge), Vector3(48.0, 1.26, 0.10))
	for x in [103.28, 107.72]:
		_box_collider(parent, Vector3(x, 1.75, core_half + 33.0), Vector3(0.18, 3.5, 0.19))


static func _box_collider(parent: Node3D, at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = at
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	parent.add_child(body)


static func _place(parent: Node3D, scene: PackedScene, at: Vector3, length: float, yaw: float,
		collision_height: float = -1.0) -> void:
	var holder := StaticBody3D.new()
	holder.position = at
	holder.rotation.y = yaw
	parent.add_child(holder)
	var visual := scene.instantiate() as Node3D
	holder.add_child(visual)
	FIT.fit_by_max_dim(visual, length, 0.0)
	var bounds: AABB = FIT._gather_aabb(visual, Transform3D.IDENTITY, AABB(), false)["box"]
	var shape := BoxShape3D.new()
	shape.size = bounds.size * Vector3(0.86, 1.0, 0.86)
	if collision_height > 0.0:
		shape.size.y = collision_height
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = Vector3(bounds.get_center().x, shape.size.y * 0.5, bounds.get_center().z)
	holder.add_child(collider)

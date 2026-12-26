extends Node3D

# Populates the coastal boulevard with original Blender-crafted buildings, props,
# tropical vegetation, and MultiMeshInstance3D batches snapped flush to the ground.

const BUILDING_DEFS := [
	{"name": "CoastalArcadeWest", "path": "res://assets/buildings/building_coastal_arcade.glb", "pos": Vector3(-26.0, 0.0, 22.0), "yaw": 180.0, "size": Vector3(18.4, 12.6, 9.6)},
	{"name": "CoastalArcadeEast", "path": "res://assets/buildings/building_coastal_arcade.glb", "pos": Vector3(28.0, 0.0, 24.0), "yaw": 180.0, "size": Vector3(18.4, 12.6, 9.6)},
	{"name": "CoastalArcadeSouth", "path": "res://assets/buildings/building_coastal_arcade.glb", "pos": Vector3(-56.0, 0.0, 22.0), "yaw": 180.0, "size": Vector3(18.4, 12.6, 9.6)},
	{"name": "BeachCafe", "path": "res://assets/buildings/building_beach_restaurant.glb", "pos": Vector3(-22.0, 0.0, -34.0), "yaw": 0.0, "size": Vector3(11.6, 5.2, 8.8)},
	{"name": "CoastalGasStation", "path": "res://assets/buildings/building_gas_station.glb", "pos": Vector3(44.0, 0.0, -32.0), "yaw": -90.0, "size": Vector3(18.0, 5.2, 14.0)},
]

const INTERIOR_SHOWCASE := {
	"path": "res://assets/interiors/interior_furniture_pack.glb",
	"pos": Vector3(-22.0, 0.0, -34.0),
	"yaw": 0.0,
}

func _ready() -> void:
	# Wait one physics frame so DefyCity trimesh collisions are active before snapping.
	call_deferred("_populate")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F8:
		GameManager.is_paused = false
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/world/ktm_heritage_district.tscn")


func _snap_y(x: float, z: float, fallback_y: float = 0.02) -> float:
	var space := get_world_3d().direct_space_state
	if space == null:
		return fallback_y
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 35.0, z), Vector3(x, -8.0, z), 1)
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		var hit_y: float = hit.position.y
		# Avoid snapping props onto skyscraper roofs; keep them at street/sidewalk level.
		if hit_y <= 3.2:
			return hit_y
	return fallback_y


func _place_scene(path: String, node_name: String, xz: Vector2, yaw_deg: float, add_box: Vector3 = Vector3.ZERO, range_end: float = 0.0, register_lamp: bool = false, scale_vec: Vector3 = Vector3.ONE) -> Node3D:
	if not ResourceLoader.exists(path):
		push_warning("CoastalBoulevard missing asset: " + path)
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate() as Node3D
	inst.name = node_name
	var gy := _snap_y(xz.x, xz.y, 0.02)
	inst.position = Vector3(xz.x, gy, xz.y)
	inst.rotation_degrees.y = yaw_deg
	inst.scale = scale_vec
	add_child(inst)
	if range_end > 0.0:
		_set_visibility_range(inst, range_end)
	if add_box != Vector3.ZERO:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = add_box
		cs.shape = box
		cs.position.y = add_box.y * 0.5
		sb.add_child(cs)
		inst.add_child(sb)
	if register_lamp:
		var emitter := Marker3D.new()
		emitter.position = Vector3(0, 4.78, 0)
		emitter.add_to_group("harbor_lamp_emitter")
		inst.add_child(emitter)
		var atmo := get_parent().get_node_or_null("HarborAtmosphere") if get_parent() != null else null
		if atmo != null and atmo.has_method("register_lamp_emitter"):
			atmo.register_lamp_emitter(inst.global_position + Vector3(0, 4.78, 0))
	return inst


func _set_visibility_range(node: Node, range_end: float) -> void:
	if node is GeometryInstance3D:
		var gi := node as GeometryInstance3D
		gi.visibility_range_end = range_end
		gi.visibility_range_end_margin = range_end * 0.12
		gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	for c in node.get_children():
		_set_visibility_range(c, range_end)


func _extract_first_mesh(path: String) -> Mesh:
	if not ResourceLoader.exists(path):
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var temp := packed.instantiate()
	var found := _find_mesh(temp)
	temp.queue_free()
	return found


func _find_mesh(node: Node) -> Mesh:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		return (node as MeshInstance3D).mesh
	for c in node.get_children():
		var m := _find_mesh(c)
		if m != null:
			return m
	return null


func _scatter_multimesh(node_name: String, path: String, transforms: Array[Transform3D], range_end: float, cast_shadows: bool) -> void:
	if transforms.is_empty():
		return
	var mesh := _extract_first_mesh(path)
	if mesh == null:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.visibility_range_end = range_end
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _populate() -> void:
	# 1. Coastal Architecture (Arcade blocks, beach café, gas station)
	for b in BUILDING_DEFS:
		_place_scene(b["path"], b["name"], Vector2(b["pos"].x, b["pos"].z), b["yaw"], b["size"], 260.0)

	# 2. Modular Interior Pack placed inside the beach café veranda zone (non-colliding prop cluster)
	var ip: Vector3 = INTERIOR_SHOWCASE["pos"]
	_place_scene(INTERIOR_SHOWCASE["path"], "CafeInteriorPack", Vector2(ip.x, ip.z - 2.0), INTERIOR_SHOWCASE["yaw"], Vector3.ZERO, 95.0)

	# 3. Ornate Victorian Street Lamps along the boulevard (register emitters for night pools)
	var lamp_spots := [
		Vector2(-14.0, -11.5), Vector2(0.0, -11.5), Vector2(14.0, -11.5), Vector2(28.0, -11.5),
		Vector2(-14.0,  11.5), Vector2(0.0,  11.5), Vector2(14.0,  11.5), Vector2(28.0,  11.5),
	]
	for i in lamp_spots.size():
		_place_scene("res://assets/environment/prop_victorian_lamp.glb", "VictorianLamp_%d" % i, lamp_spots[i], 0.0, Vector3(0.32, 5.2, 0.32), 185.0, true)

	# 4. Vertical Coastal Banner Poles matching reference crimson/cream/gold banners
	var banner_spots := [
		Vector2(-18.0, 14.2), Vector2(-6.0, 14.2), Vector2(6.0, 14.2), Vector2(18.0, 14.2),
		Vector2(30.0, 14.2),
	]
	for i in banner_spots.size():
		_place_scene("res://assets/environment/prop_banner_pole.glb", "CoastalBanner_%d" % i, banner_spots[i], 180.0, Vector3.ZERO, 170.0)

	# 5. Speed Limit 30 & Blue P Parking Signs + Bus Stop
	_place_scene("res://assets/environment/prop_sign_speed_30.glb", "SignSpeed30", Vector2(-7.8, -10.2), 180.0, Vector3(0.18, 3.0, 0.18), 160.0)
	_place_scene("res://assets/environment/prop_sign_parking.glb", "SignParking", Vector2(-10.2, -10.6), 180.0, Vector3(0.18, 2.8, 0.18), 160.0)
	_place_scene("res://assets/environment/prop_bus_stop.glb", "CoastalBusStop", Vector2(18.5, 13.5), 180.0, Vector3(4.2, 2.6, 2.0), 185.0)

	# 6. MultiMeshInstance3D: Checkered Road Barrels & Orange Traffic Cones
	var barrel_xforms: Array[Transform3D] = []
	for p in [
		Vector2(-12.2, -10.8), Vector2(-11.4, -10.5), Vector2(-9.6, -10.9),
		Vector2(-6.8, -10.4), Vector2(-6.1, -10.7), Vector2(16.2, -11.0), Vector2(17.0, -10.8),
	]:
		barrel_xforms.append(Transform3D(Basis.IDENTITY, Vector3(p.x, _snap_y(p.x, p.y, 0.02), p.y)))
	_scatter_multimesh("CheckeredBarrelsMM", "res://assets/environment/prop_road_barrel.glb", barrel_xforms, 140.0, true)

	var cone_xforms: Array[Transform3D] = []
	for p in [
		Vector2(-12.8, -10.1), Vector2(-10.7, -9.8), Vector2(-7.3, -9.9),
		Vector2(15.4, -10.1), Vector2(17.8, -10.0), Vector2(22.5, -10.4),
	]:
		cone_xforms.append(Transform3D(Basis.IDENTITY, Vector3(p.x, _snap_y(p.x, p.y, 0.02), p.y)))
	_scatter_multimesh("TrafficConesMM", "res://assets/environment/prop_traffic_cone.glb", cone_xforms, 120.0, false)

	# 7. MultiMeshInstance3D: Sandstone Promenade Balustrade + Solid Guardrail Colliders
	var bal_xforms: Array[Transform3D] = []
	for i in range(12):
		var bx := -22.0 + i * 4.0
		var bz := -14.2
		bal_xforms.append(Transform3D(Basis.IDENTITY, Vector3(bx, _snap_y(bx, bz, 0.02), bz)))
	_scatter_multimesh("PromenadeBalustradeMM", "res://assets/environment/prop_balustrade.glb", bal_xforms, 210.0, true)
	var rail_body := StaticBody3D.new()
	rail_body.name = "BalustradeCollider"
	rail_body.collision_layer = 1
	var rail_shape := CollisionShape3D.new()
	var rail_box := BoxShape3D.new()
	rail_box.size = Vector3(48.0, 1.35, 0.55)
	rail_shape.shape = rail_box
	rail_shape.position = Vector3(0.0, _snap_y(0.0, -14.2, 0.02) + 0.65, -14.2)
	rail_body.add_child(rail_shape)
	add_child(rail_body)

	# 8. MultiMeshInstance3D: Agave Rosettes & Tropical Hibiscus Bushes
	var agave_xforms: Array[Transform3D] = []
	for i in range(10):
		var ax := -19.5 + i * 4.4
		var az := -13.1
		var sc := 0.85 + fmod(i * 0.37, 0.45)
		var b := Basis.from_euler(Vector3(0.0, i * 1.15, 0.0)).scaled(Vector3.ONE * sc)
		agave_xforms.append(Transform3D(b, Vector3(ax, _snap_y(ax, az, 0.02), az)))
	_scatter_multimesh("CoastalAgaveMM", "res://assets/environment/prop_agave.glb", agave_xforms, 150.0, true)

	var bush_xforms: Array[Transform3D] = []
	for i in range(12):
		var bx := -21.0 + i * 3.8
		var bz := -15.4 if i % 2 == 0 else 13.4
		var sc := 0.80 + fmod(i * 0.29, 0.48)
		var b := Basis.from_euler(Vector3(0.0, i * 1.72, 0.0)).scaled(Vector3.ONE * sc)
		bush_xforms.append(Transform3D(b, Vector3(bx, _snap_y(bx, bz, 0.02), bz)))
	_scatter_multimesh("TropicalBushesMM", "res://assets/environment/prop_tropical_bush.glb", bush_xforms, 155.0, true)

	# 9. Additional Feathered Palm Trees framing the promenade
	var palm_spots := [
		Vector2(-19.5, -12.6), Vector2(-11.0, -12.8), Vector2(3.5, -12.6),
		Vector2(15.0, -12.6), Vector2(26.5, -12.8), Vector2(-24.5, 13.8),
	]
	for i in palm_spots.size():
		var sc := 0.88 + fmod(i * 0.19, 0.32)
		_place_scene("res://assets/environment/palm_tree.glb", "CoastalPalm_%d" % i, palm_spots[i], i * 67.0, Vector3(0.55, 8.0, 0.55), 240.0, false, Vector3(sc, sc, sc))

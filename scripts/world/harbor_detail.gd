extends RefCounted

const KIT := "res://assets/environment/city_detail/"
const STREAM := preload("res://scripts/world/harbor_detail_stream.gd")
const ASSETS := {
	&"WindowFrames": preload(KIT + "window_frame.glb"),
	&"Balconies": preload(KIT + "balcony.glb"),
	&"Condensers": preload(KIT + "condenser.glb"),
	&"RoofPlant": preload(KIT + "roof_plant.glb"),
	&"BuildingEntries": preload(KIT + "entry.glb"),
	&"TrafficSignals": preload(KIT + "traffic_signal.glb"),
	&"StormDrains": preload(KIT + "drain.glb"),
	&"Wayfinding": preload(KIT + "wayfinding.glb"),
}


static func add_architecture(parent: Node3D, towers: MeshInstance3D, low_rises: Array[MeshInstance3D]) -> void:
	var district := Node3D.new()
	district.name = "BuildingDetail"
	parent.add_child(district)
	var poses := {}
	for asset: StringName in ASSETS:
		poses[asset] = []
	poses[&"RoofCoping"] = []
	var random := RandomNumberGenerator.new()
	random.seed = 482811
	_detail_shell(towers, poses, district, true, random)
	for wall: MeshInstance3D in low_rises:
		_detail_shell(wall, poses, district, false, random)
	_lay_street_details(poses, parent)
	var coping_finish := StandardMaterial3D.new()
	coping_finish.albedo_color = Color(0.51, 0.49, 0.45)
	coping_finish.roughness = 0.82
	var coping := BoxMesh.new()
	coping.material = coping_finish
	_batch(district, &"RoofCoping", coping, Transform3D.IDENTITY, poses[&"RoofCoping"], 44.0, 0.0, 250.0, true)
	for asset: StringName in ASSETS:
		var cutoff := 72.0 if asset == &"WindowFrames" else 132.0
		if asset == &"RoofPlant":
			cutoff = 176.0
		batch_scene(district, asset, ASSETS[asset], poses[asset], 40.0, 0.0, cutoff, asset != &"WindowFrames")


static func _detail_shell(source: MeshInstance3D, poses: Dictionary, parent: Node3D,
		is_tower: bool, random: RandomNumberGenerator) -> void:
	var transform := parent.global_transform.affine_inverse() * source.global_transform
	for surface in source.mesh.get_surface_count():
		var mesh: Array = source.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = mesh[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = mesh[Mesh.ARRAY_INDEX]
		var normals: PackedVector3Array = mesh[Mesh.ARRAY_NORMAL]
		var uvs: PackedVector2Array = mesh[Mesh.ARRAY_TEX_UV]
		if uvs.is_empty() or normals.is_empty() or indices.is_empty():
			continue
		for offset in range(0, indices.size() - 5, 6):
			var corners: Array[int] = []
			var normal := (transform.basis * normals[indices[offset]]).normalized()
			for i in range(offset, offset + 6):
				var index := indices[i]
				if not corners.has(index):
					corners.append(index)
			if corners.size() != 4 or normal.y < -0.25:
				continue
			var flat := true
			for index in corners:
				if (transform.basis * normals[index]).normalized().dot(normal) < 0.99:
					flat = false
					break
			if not flat:
				continue
			if normal.y > 0.97:
				var roof_origin := Vector3.ZERO
				for index in corners:
					roof_origin += transform * vertices[index] * 0.25
				var a := transform * vertices[corners[0]]
				var b := transform * vertices[corners[1]]
				var c := transform * vertices[corners[2]]
				var area := (b - a).cross(c - a).length()
				if roof_origin.y > 4.5 and area > 40.0:
					poses[&"RoofPlant"].append(Transform3D(Basis(Vector3.UP, atan2(b.x - a.x, b.z - a.z)), roof_origin))
					if is_tower:
						_make_roof_occluder(parent, vertices, corners, transform, roof_origin)
						_add_roof_coping(vertices, corners, transform, roof_origin, poses[&"RoofCoping"])
				continue
			if absf(normal.y) > 0.05:
				continue

			var uv_corners := [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1)]
			var points := PackedVector3Array()
			for expected: Vector2 in uv_corners:
				for index in corners:
					if uvs[index].distance_squared_to(expected) < 0.001:
						points.append(transform * vertices[index])
						break
			if points.size() != 3:
				continue
			var origin := points[0]
			var across := points[1] - origin
			var up := points[2] - origin
			if absf(up.y) < 2.7 or across.length() < 4.0:
				continue
			var frame_basis := Basis(Vector3.UP.cross(normal).normalized(), Vector3.UP, normal)
			if is_tower and across.length() >= 7.0 and absf(up.y) >= 10.0:
				_add_tower_windows(poses, origin, across, up, frame_basis, random)
			elif not is_tower and origin.y < 1.3 and origin.y + up.y > 3.5:
				var entry := origin + across * 0.5 + normal * 0.045
				entry.y = 1.0
				poses[&"BuildingEntries"].append(Transform3D(frame_basis, entry))
				if across.length() > 8.0:
					var ac := entry + across * 0.23 + Vector3.UP * 3.1
					poses[&"Condensers"].append(Transform3D(frame_basis, ac))


static func _add_tower_windows(poses: Dictionary, origin: Vector3, span: Vector3, rise: Vector3,
		frame: Basis, random: RandomNumberGenerator) -> void:
	var width := span.length() * 0.104
	var height := absf(rise.y) * 0.030
	# The source window atlas is six by ten. Near frames sit on its existing glazing.
	var scaled_frame := frame * Basis.from_scale(Vector3(width, height, 1.0))
	for row in range(10):
		var fraction := 0.084 + row * 0.092
		var y := origin.y + rise.y * fraction
		if y < 3.1:
			continue
		for col in range(6):
			var pos := origin + span * (0.156 + col * 0.140) + rise * fraction + frame.z * 0.053
			poses[&"WindowFrames"].append(Transform3D(scaled_frame, pos))
			if row < 4 and y > 5.0 and width > 1.1:
				var chance := random.randf()
				if chance < 0.055:
					pos.y -= height * 0.55
					poses[&"Balconies"].append(Transform3D(frame, pos))
				elif chance < 0.16:
					pos.y -= height * 0.43
					poses[&"Condensers"].append(Transform3D(frame, pos))


static func _add_roof_coping(vertices: PackedVector3Array, corners: Array[int], transform: Transform3D,
		center: Vector3, poses: Array) -> void:
	var points: Array[Vector3] = []
	for index in corners:
		points.append(transform * vertices[index])
	points.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return atan2(a.z - center.z, a.x - center.x) < atan2(b.z - center.z, b.x - center.x))
	for i in points.size():
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		var direction := b - a
		if direction.length() < 2.0:
			continue
		var height := 0.54 if center.y > 38.0 else 0.42
		var midpoint := (a + b) * 0.5
		var inward := (center - midpoint).normalized() * 0.22
		var orientation := Basis.looking_at(direction.normalized(), Vector3.UP, true)
		var size := Vector3(0.30, height, direction.length() - 0.28)
		poses.append(Transform3D(orientation * Basis.from_scale(size), midpoint + inward + Vector3.UP * height * 0.5))


static func _make_roof_occluder(parent: Node3D, vertices: PackedVector3Array, corners: Array[int],
		transform: Transform3D, center: Vector3) -> void:
	var points := PackedVector3Array()
	for index in corners:
		points.append(transform * vertices[index])
	var edges: Array[Vector3] = [points[1] - points[0], points[2] - points[0], points[3] - points[0]]
	edges.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.length_squared() < b.length_squared())
	if center.y < 12.0 or absf(edges[0].normalized().dot(edges[1].normalized())) > 0.035:
		return
	var box := BoxOccluder3D.new()
	box.size = Vector3(edges[0].length() * 0.89, center.y - 4.0, edges[1].length() * 0.89)
	var occluder := OccluderInstance3D.new()
	occluder.occluder = box
	occluder.rotation.y = atan2(-edges[0].z, edges[0].x)
	occluder.position = Vector3(center.x, (center.y + 2.0) * 0.5, center.z)
	parent.add_child(occluder)


static func _lay_street_details(poses: Dictionary, parent: Node3D) -> void:
	for site: Vector4 in [Vector4(-22.1, 1.03, -11.7, 0.48), Vector4(-29, 1.03, 8.0, -2.65),
			Vector4(24, 1.03, -7.2, -2.65), Vector4(20.4, 1.03, -28.7, 0.48)]:
		poses[&"TrafficSignals"].append(Transform3D(Basis(Vector3.UP, site.w), Vector3(site.x, site.y, site.z)))
		_add_post_collider(parent, Vector3(site.x, site.y, site.z), 0.15, 4.9)
	for site: Vector4 in [Vector4(-11.9, 1.03, -19.1, 0.48), Vector4(18.9, 1.03, -4.2, -2.65),
			Vector4(-26.2, 1.03, 17.2, -2.65)]:
		poses[&"Wayfinding"].append(Transform3D(Basis(Vector3.UP, site.w), Vector3(site.x, site.y, site.z)))
		_add_post_collider(parent, Vector3(site.x, site.y, site.z), 0.07, 3.3)
	for site: Vector3 in [Vector3(-9.1, 0.705, -16.06), Vector3(-20.0, 0.705, -10.4),
			Vector3(16.8, 0.705, -4.85), Vector3(24.5, 0.705, -8.85), Vector3(-11.0, 0.705, 7.0)]:
		poses[&"StormDrains"].append(Transform3D(Basis(Vector3.UP, 0.48), site))

	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.76, 0.74, 0.67)
	paint.roughness = 0.93
	var stripe := PlaneMesh.new()
	stripe.size = Vector2(0.57, 3.2)
	stripe.material = paint
	var poses_2d: Array = []
	var angle := -1.086
	var orientation := Basis(Vector3.UP, angle)
	for i in range(11):
		var cross_section := orientation.x * (float(i - 5) * 1.08)
		poses_2d.append(Transform3D(orientation, Vector3(-22.7, 0.696, -2.22) + cross_section))
	_batch(parent, &"Crosswalk", stripe, Transform3D.IDENTITY, poses_2d, 40.0, 0.0, 100.0, false)


static func _add_post_collider(parent: Node3D, base: Vector3, radius: float, height: float) -> void:
	var post := StaticBody3D.new()
	post.position = base + Vector3.UP * height * 0.5
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var collision := CollisionShape3D.new()
	collision.shape = shape
	post.add_child(collision)
	parent.add_child(post)


static func batch_scene(parent: Node3D, label: StringName, scene: PackedScene, poses: Array,
		tile_size: float, begin: float = 0.0, end: float = 0.0, shadows: bool = true,
		shadow_only: bool = false) -> void:
	var source := scene.instantiate()
	var visual := source.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var mesh := visual.mesh
	var mesh_transform := visual.transform
	source.free()
	_batch(parent, label, mesh, mesh_transform, poses, tile_size, begin, end, shadows, shadow_only)


static func _batch(parent: Node3D, label: StringName, mesh: Mesh, mesh_transform: Transform3D,
		poses: Array, tile_size: float, begin: float, end: float, shadows: bool, shadow_only: bool = false) -> void:
	if poses.is_empty():
		return
	var tiles := {}
	for pose: Transform3D in poses:
		var tile := Vector2i(floori(pose.origin.x / tile_size), floori(pose.origin.z / tile_size))
		if not tiles.has(tile):
			tiles[tile] = []
		tiles[tile].append(pose * mesh_transform)
	var group := Node3D.new()
	group.name = label
	parent.add_child(group)
	var streamer := parent.get_node_or_null("DetailStreamer")
	if streamer == null:
		streamer = STREAM.new()
		streamer.name = "DetailStreamer"
		parent.add_child(streamer)
	var shadow_mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if shadow_only:
		shadow_mode = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	for tile: Vector2i in tiles:
		var transforms: Array = tiles[tile]
		var center := Vector3((tile.x + 0.5) * tile_size, transforms[0].origin.y, (tile.y + 0.5) * tile_size)
		streamer.register(group, mesh, center, transforms, tile_size, begin, end, shadow_mode)

extends RefCounted

const COAST_SHADER := preload("res://shaders/harbor_coast.gdshader")
const SCRUB := preload("res://assets/environment/city_detail/coastal_scrub.glb")
const ROCK := preload("res://assets/environment/city_detail/coastal_rock.glb")
const DETAIL := preload("res://scripts/world/harbor_detail.gd")


static func build(parent: Node3D, edge: float) -> void:
	var coast := Node3D.new()
	coast.name = "HarborHeadlands"
	parent.add_child(coast)
	var pbr := ShaderMaterial.new()
	pbr.shader = COAST_SHADER
	pbr.set_shader_parameter("sand", preload("res://assets/textures/sand_albedo.png"))
	pbr.set_shader_parameter("grass", preload("res://assets/textures/grass_albedo.png"))
	pbr.set_shader_parameter("rock", preload("res://assets/textures/rock_albedo.png"))
	pbr.set_shader_parameter("rock_normal", preload("res://assets/textures/rock_normal.png"))
	var headlands := [
		Vector4(-170.0, -edge - 82.0, 146.0, 35.0),
		Vector4(-edge - 105.0, 99.0, 146.0, 49.0),
		Vector4(edge + 138.0, -169.0, 178.0, 76.0),
	]
	var random := RandomNumberGenerator.new()
	random.seed = 86342
	var rock_poses: Array = []
	var scrub_poses: Array = []
	for index in headlands.size():
		var data: Vector4 = headlands[index]
		var noise := FastNoiseLite.new()
		noise.seed = 39281 + index
		noise.frequency = 0.041
		var geometry := _build_headland(noise, data)
		geometry.material_override = pbr
		coast.add_child(geometry)
		for i in 78:
			var angle := random.randf() * TAU
			var radius := random.randf_range(0.36, 0.91) * data.z
			var point := Vector2(data.x, data.y) + Vector2(cos(angle), sin(angle) * 0.78) * radius
			var elevation := _elevation(point, data, noise)
			if elevation < -0.7:
				continue
			var scale := random.randf_range(1.0, 2.85)
			var pose := Transform3D(Basis(Vector3.UP, angle).scaled(Vector3.ONE * scale),
				Vector3(point.x, elevation, point.y))
			if i % 3 == 0 or elevation < 2.0:
				rock_poses.append(pose)
			else:
				scrub_poses.append(pose)
	DETAIL.batch_scene(coast, &"HeadlandRock", ROCK, rock_poses, 56.0, 0.0, 325.0, false)
	DETAIL.batch_scene(coast, &"HeadlandScrub", SCRUB, scrub_poses, 56.0, 0.0, 255.0, false)


static func _elevation(point: Vector2, shape: Vector4, noise: FastNoiseLite) -> float:
	var delta := point - Vector2(shape.x, shape.y)
	var normalized := Vector2(delta.x, delta.y / 0.78) / shape.z
	var edge_noise := noise.get_noise_2d(point.x, point.y)
	var radial := normalized.length() - edge_noise * 0.13
	var body := 1.0 - smoothstep(0.25, 0.99, radial)
	var ridge := 0.68 + 0.32 * cos(delta.x * 0.027 + delta.y * 0.019)
	return -3.7 + shape.w * pow(maxf(0, body), 1.54) * ridge + edge_noise * body * 6.2


static func _build_headland(noise: FastNoiseLite, shape: Vector4) -> MeshInstance3D:
	const SEGMENTS := 38
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for z in range(SEGMENTS + 1):
		for x in range(SEGMENTS + 1):
			var u := float(x) / SEGMENTS - 0.5
			var v := float(z) / SEGMENTS - 0.5
			var point := Vector2(shape.x + u * shape.z * 2.3, shape.y + v * shape.z * 1.95)
			var value := _elevation(point, shape, noise)
			var dx := _elevation(point + Vector2(1, 0), shape, noise) - _elevation(point - Vector2(1, 0), shape, noise)
			var dz := _elevation(point + Vector2(0, 1), shape, noise) - _elevation(point - Vector2(0, 1), shape, noise)
			vertices.append(Vector3(point.x, value, point.y))
			normals.append(Vector3(-dx, 2.0, -dz).normalized())
			if x < SEGMENTS and z < SEGMENTS:
				var a := z * (SEGMENTS + 1) + x
				var b := a + SEGMENTS + 1
				indices.append_array(PackedInt32Array([a, a + 1, b, a + 1, b + 1, b]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	return instance

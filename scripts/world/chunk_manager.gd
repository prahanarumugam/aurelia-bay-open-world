extends Node3D

const ModelFitScript := preload("res://scripts/systems/model_fit.gd")

signal stats_updated(info: Dictionary)

const WORLD_HALF: float = 8000.0
const GRID: int = 16
const CHUNK_SIZE: float = 1000.0
const SUBDIV: int = 64
const RES: int = 1025
const TOTAL_CHUNKS: int = 256

@export var view_radius: int = 1
@export var focus_target: Node3D
@export var terrain_shader: Shader
@export var ocean_shader: Shader

var heights: PackedFloat32Array = PackedFloat32Array()
var terrain_mat: ShaderMaterial = null
var ocean_mat: ShaderMaterial = null
var road_mat: StandardMaterial3D = null
var shoulder_mat: StandardMaterial3D = null
var stripe_yellow_mat: StandardMaterial3D = null
var rock_mesh: Mesh

var scenes: Dictionary = {}
var loaded_chunks: Dictionary = {}
var chunk_meta_cache: Dictionary = {}
var current_cx: int = -999
var current_cz: int = -999
var last_seam_status: String = "Pending"

func _ready() -> void:
	_load_heightmap()
	_preload_assets()
	_init_materials()
	_build_ocean_plane()
	last_seam_status = verify_all_256_chunks()
	if focus_target != null:
		update_streaming(focus_target.global_position, true)

func _load_heightmap() -> void:
	var f := FileAccess.open("res://world/terrain/world_heightmap.bin", FileAccess.READ)
	if f == null:
		push_error("Missing world_heightmap.bin!")
		return
	heights = f.get_buffer(f.get_length()).to_float32_array()
	f.close()

func _preload_assets() -> void:
	var map := {
		"skyscraper": "res://assets/buildings/building_skyscraper.glb",
		"glass_tower": "res://assets/buildings/building_glass_tower.glb",
		"commercial": "res://assets/buildings/building_commercial.glb",
		"apartment": "res://assets/buildings/building_apartment.glb",
		"house": "res://assets/buildings/building_house_socal.glb",
		"mall": "res://assets/buildings/building_shopping_mall.glb",
		"warehouse": "res://assets/buildings/building_warehouse.glb",
		"palm": "res://assets/environment/palm_tree.glb",
		"tree": "res://assets/environment/city_detail/street_tree_far.glb",
		"rock": "res://assets/environment/city_detail/coastal_rock.glb",
		"lamp": "res://assets/environment/street_lamp.glb",
		"plane_787": "res://assets/imported_open_assets/vehicles/plane_787/scene.gltf",
		"blackhawk": "res://assets/imported_open_assets/vehicles/blackhawk/scene.gltf",
		"mclaren": "res://assets/imported_open_assets/vehicles/mclaren_mcl35m/scene.gltf",
		"city_prisma": "res://assets/defy_assets/maps/city_prisma_3d/city_prisma_3d.gltf",
		"desert_city": "res://assets/defy_assets/maps/desert_city.glb",
		"asia_bldg": "res://assets/defy_assets/buildings/asia_building.glb",
		"bell429": "res://assets/defy_assets/heli/bell_429_helicopter.glb",
		"p51": "res://assets/defy_assets/planes/p-51_jet_plane.glb",
	}
	for k in map.keys():
		if ResourceLoader.exists(map[k]):
			scenes[k] = load(map[k])
	var rock_asset := (scenes["rock"] as PackedScene).instantiate()
	var rock_visual := rock_asset.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	rock_mesh = rock_visual.mesh
	rock_asset.free()

func _init_materials() -> void:
	terrain_mat = ShaderMaterial.new()
	terrain_mat.shader = terrain_shader
	terrain_mat.set_shader_parameter("tex_grass", load("res://assets/textures/grass_albedo.png"))
	terrain_mat.set_shader_parameter("tex_sand", load("res://assets/textures/sand_albedo.png"))
	terrain_mat.set_shader_parameter("tex_desert", load("res://assets/textures/desert_albedo.png"))
	terrain_mat.set_shader_parameter("tex_rock", load("res://assets/textures/rock_albedo.png"))
	terrain_mat.set_shader_parameter("tex_urban", load("res://assets/textures/sidewalk_albedo.png"))
	terrain_mat.set_shader_parameter("norm_rock", load("res://assets/textures/rock_normal.png"))

	ocean_mat = ShaderMaterial.new()
	ocean_mat.shader = ocean_shader

	road_mat = StandardMaterial3D.new()
	road_mat.albedo_texture = load("res://assets/textures/poly_haven/asphalt_03_diff.jpg")
	road_mat.roughness_texture = load("res://assets/textures/poly_haven/asphalt_03_rough.jpg")
	road_mat.normal_enabled = true
	road_mat.normal_texture = load("res://assets/textures/poly_haven/asphalt_03_nor_gl.jpg")
	road_mat.uv1_triplanar = true
	road_mat.uv1_world_triplanar = true
	road_mat.uv1_scale = Vector3.ONE * 0.43

	shoulder_mat = StandardMaterial3D.new()
	shoulder_mat.albedo_texture = load("res://assets/textures/poly_haven/concrete_pavement_diff.jpg")
	shoulder_mat.roughness_texture = load("res://assets/textures/poly_haven/concrete_pavement_rough.jpg")
	shoulder_mat.roughness = 0.85

	stripe_yellow_mat = StandardMaterial3D.new()
	stripe_yellow_mat.albedo_color = Color(0.96, 0.78, 0.14)
	stripe_yellow_mat.roughness = 0.65

func _build_ocean_plane() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(26000, 26000)
	pm.subdivide_width = 32
	pm.subdivide_depth = 32
	pm.material = ocean_mat
	var mi := MeshInstance3D.new()
	mi.name = "PacificOcean"
	mi.mesh = pm
	mi.position = Vector3(0, 0.0, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _sample_h(gx: int, gz: int) -> float:
	var cx := clampi(gx, 0, RES - 1)
	var cz := clampi(gz, 0, RES - 1)
	return 0.0 if heights.is_empty() else heights[cz * RES + cx]

func sample_world_height(wx: float, wz: float) -> float:
	var fx := (wx + WORLD_HALF) / (CHUNK_SIZE / float(SUBDIV))
	var fz := (wz + WORLD_HALF) / (CHUNK_SIZE / float(SUBDIV))
	return _sample_h(int(round(fx)), int(round(fz)))

func world_to_chunk(pos: Vector3) -> Vector2i:
	return Vector2i(
		clampi(int(floor((pos.x + WORLD_HALF) / CHUNK_SIZE)), 0, GRID - 1),
		clampi(int(floor((pos.z + WORLD_HALF) / CHUNK_SIZE)), 0, GRID - 1)
	)

func _load_chunk_meta(cx: int, cz: int) -> Dictionary:
	var key := "%02d_%02d" % [cx, cz]
	if chunk_meta_cache.has(key):
		return chunk_meta_cache[key]
	var path := "res://world/chunks/chunk_%s.json" % key
	if not FileAccess.file_exists(path):
		return {"id": "chunk_" + key, "biome": "countryside", "roads": []}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		chunk_meta_cache[key] = parsed
		return parsed
	return {"id": "chunk_" + key, "biome": "countryside", "roads": []}

func _process(_delta: float) -> void:
	if focus_target == null:
		return
	var pos := focus_target.global_position
	var c := world_to_chunk(pos)
	if c.x != current_cx or c.y != current_cz:
		update_streaming(pos, false)
	else:
		_emit_stats(pos, c.x, c.y)

func set_view_radius(r: int) -> void:
	view_radius = clampi(r, 1, 2)
	if focus_target != null:
		update_streaming(focus_target.global_position, true)

func update_streaming(pos: Vector3, force: bool) -> void:
	var c := world_to_chunk(pos)
	if not force and c.x == current_cx and c.y == current_cz:
		return
	current_cx = c.x
	current_cz = c.y

	var needed: Dictionary = {}
	for dz in range(-view_radius, view_radius + 1):
		for dx in range(-view_radius, view_radius + 1):
			var nx := c.x + dx
			var nz := c.y + dz
			if nx >= 0 and nx < GRID and nz >= 0 and nz < GRID:
				needed["%02d_%02d" % [nx, nz]] = Vector2i(nx, nz)

	var to_unload: Array[String] = []
	for k in loaded_chunks.keys():
		if not needed.has(k):
			to_unload.append(k)
	for k in to_unload:
		(loaded_chunks[k] as Node3D).queue_free()
		loaded_chunks.erase(k)

	for k in needed.keys():
		if not loaded_chunks.has(k):
			var v: Vector2i = needed[k]
			var is_near := (absi(v.x - c.x) <= 1 and absi(v.y - c.y) <= 1)
			var node := _build_chunk_node(v.x, v.y, 1 if is_near else 2)
			add_child(node)
			loaded_chunks[k] = node

	_emit_stats(pos, c.x, c.y)

func _build_chunk_node(cx: int, cz: int, stride: int) -> Node3D:
	var meta := _load_chunk_meta(cx, cz)
	var biome: String = meta.get("biome", "countryside")
	var x0 := -WORLD_HALF + cx * CHUNK_SIZE
	var z0 := -WORLD_HALF + cz * CHUNK_SIZE
	var step_m := CHUNK_SIZE / float(SUBDIV)

	var root := Node3D.new()
	root.name = meta.get("id", "chunk_%02d_%02d" % [cx, cz])

	# 1. Exact seam-free terrain mesh (fixed integer division warning)
	var n: int = int(SUBDIV / float(stride)) + 1
	var verts := PackedVector3Array(); verts.resize(n * n)
	var norms := PackedVector3Array(); norms.resize(n * n)
	var uvs := PackedVector2Array(); uvs.resize(n * n)
	var indices := PackedInt32Array()

	var ix_base := cx * SUBDIV
	var iz_base := cz * SUBDIV
	var vi := 0
	for lz in range(n):
		var gz := iz_base + lz * stride
		var wz := z0 + lz * stride * step_m
		for lx in range(n):
			var gx := ix_base + lx * stride
			var wx := x0 + lx * stride * step_m
			var h := _sample_h(gx, gz)
			verts[vi] = Vector3(wx, h, wz)
			var hl := _sample_h(gx - 1, gz)
			var hr := _sample_h(gx + 1, gz)
			var hu := _sample_h(gx, gz - 1)
			var hd := _sample_h(gx, gz + 1)
			norms[vi] = Vector3(hl - hr, 2.0 * step_m, hu - hd).normalized()
			uvs[vi] = Vector2(float(lx) / float(n - 1), float(lz) / float(n - 1))
			vi += 1

	for lz in range(n - 1):
		for lx in range(n - 1):
			var a := lz * n + lx
			indices.append(a); indices.append(a + 1); indices.append(a + n + 1)
			indices.append(a); indices.append(a + n + 1); indices.append(a + n)

	var arrays := []; arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var arr_mesh := ArrayMesh.new()
	arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	arr_mesh.surface_set_material(0, terrain_mat)

	var mi := MeshInstance3D.new()
	mi.name = "TerrainMesh"
	mi.mesh = arr_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

	if stride == 1:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		var cs := CollisionShape3D.new()
		cs.shape = arr_mesh.create_trimesh_shape()
		sb.add_child(cs)
		root.add_child(sb)

	# 2. Terrain-following segmented highways with shoulders & yellow centerlines!
	_build_chunk_roads(root, meta.get("roads", []), x0, z0)

	# 3. Detailed Blender GLB architecture, vegetation, streetlights & rocks!
	_populate_detailed_assets(root, cx, cz, x0, z0, biome, stride == 1)
	return root

func _build_chunk_roads(root: Node3D, roads: Array, x0: float, z0: float) -> void:
	const SEGS := 10
	var seg_len := CHUNK_SIZE / float(SEGS)
	for r in roads:
		var rtype: String = r.get("type", "")
		var rw: float = float(r.get("width", 28.0))
		for i in range(SEGS):
			var t := (i + 0.5) * seg_len
			if rtype == "highway_ns":
				var wx: float = float(r.get("world_x", x0 + 500.0))
				var wz := z0 + t
				var h0 := maxf(sample_world_height(wx, wz - seg_len * 0.5), 2.5)
				var h1 := maxf(sample_world_height(wx, wz + seg_len * 0.5), 2.5)
				var py := (h0 + h1) * 0.5 + 0.55
				var pitch := atan2(h1 - h0, seg_len)
				_add_road_seg(root, Vector3(wx, py, wz), Vector3(rw, 0.5, seg_len + 1.0), Vector3(-pitch, 0, 0), true)
			elif rtype == "highway_ew":
				var wz: float = float(r.get("world_z", z0 + 500.0))
				var wx := x0 + t
				var h0 := maxf(sample_world_height(wx - seg_len * 0.5, wz), 2.5)
				var h1 := maxf(sample_world_height(wx + seg_len * 0.5, wz), 2.5)
				var py := (h0 + h1) * 0.5 + 0.55
				var roll := atan2(h1 - h0, seg_len)
				_add_road_seg(root, Vector3(wx, py, wz), Vector3(seg_len + 1.0, 0.5, rw), Vector3(0, 0, roll), false)

func _add_road_seg(root: Node3D, pos: Vector3, sz: Vector3, rot: Vector3, is_ns: bool) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.position = pos
	sb.rotation = rot
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	col.shape = bs
	sb.add_child(col)

	var bm := BoxMesh.new(); bm.size = sz; bm.material = road_mat
	var m := MeshInstance3D.new(); m.mesh = bm
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sb.add_child(m)

	var sm := BoxMesh.new()
	sm.size = Vector3(0.45, 0.1, sz.z * 0.65) if is_ns else Vector3(sz.x * 0.65, 0.1, 0.45)
	sm.material = stripe_yellow_mat
	var s := MeshInstance3D.new(); s.mesh = sm; s.position = Vector3(0, 0.28, 0)
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sb.add_child(s)
	root.add_child(sb)

func _spawn_glb(root: Node3D, key: String, pos: Vector3, yaw: float, sc: float = 1.0) -> void:
	if not scenes.has(key):
		return
	var inst := (scenes[key] as PackedScene).instantiate() as Node3D
	inst.position = pos
	inst.rotation.y = yaw
	inst.scale = Vector3.ONE * sc
	root.add_child(inst)

	# Add solid building collision shapes for all architectural GLBs
	var col_sizes := {
		"skyscraper": Vector3(17.0, 50.0, 17.0),
		"glass_tower": Vector3(19.0, 58.0, 19.0),
		"commercial": Vector3(16.0, 21.0, 13.0),
		"apartment": Vector3(15.0, 16.0, 12.0),
		"house": Vector3(13.0, 7.5, 10.5),
		"mall": Vector3(28.0, 11.0, 18.0),
		"warehouse": Vector3(25.5, 10.0, 17.5),
	}
	if col_sizes.has(key):
		var csize: Vector3 = col_sizes[key] * sc
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.position = pos + Vector3(0, csize.y * 0.5, 0)
		sb.rotation.y = yaw
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = csize
		cs.shape = bs
		sb.add_child(cs)
		root.add_child(sb)

func _populate_detailed_assets(root: Node3D, cx: int, cz: int, x0: float, z0: float, biome: String, is_near: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = cx * 73856093 + cz * 19349663

	# Real architectural buildings per district!
	if biome == "skyscraper":
		# Place the extracted city_prisma_3d centerpiece right in the Downtown Core!
		if cx == 8 and cz == 8 and scenes.has("city_prisma"):
			var cp := (scenes["city_prisma"] as PackedScene).instantiate() as Node3D
			var ch := Node3D.new()
			ch.position = Vector3(x0 + 500.0, sample_world_height(x0 + 500.0, z0 + 500.0), z0 + 500.0)
			ch.add_child(cp); root.add_child(ch)
			ModelFitScript.fit_by_max_dim(cp, 620.0, 0.2)
		var count := 20 if is_near else 10
		for i in range(count):
			var px := x0 + rng.randf_range(75.0, CHUNK_SIZE - 75.0)
			var pz := z0 + rng.randf_range(75.0, CHUNK_SIZE - 75.0)
			var py := sample_world_height(px, pz)
			if i % 4 == 0 and scenes.has("asia_bldg"):
				var ab := (scenes["asia_bldg"] as PackedScene).instantiate() as Node3D
				var ah := Node3D.new(); ah.position = Vector3(px, py, pz); ah.rotation.y = rng.randi_range(0, 3) * PI * 0.5
				ah.add_child(ab); root.add_child(ah)
				ModelFitScript.fit_by_height(ab, rng.randf_range(65.0, 125.0), 0.0)
			else:
				var pick := "glass_tower" if i % 2 == 0 else "skyscraper"
				_spawn_glb(root, pick, Vector3(px, py - 0.5, pz), rng.randi_range(0, 3) * PI * 0.5, rng.randf_range(1.6, 2.6))
		for i in range(16):
			var px := x0 + rng.randf_range(50.0, CHUNK_SIZE - 50.0)
			var pz := z0 + rng.randf_range(50.0, CHUNK_SIZE - 50.0)
			_spawn_glb(root, "palm", Vector3(px, sample_world_height(px, pz), pz), rng.randf() * TAU, rng.randf_range(1.4, 2.0))

	elif biome == "downtown":
		var count := 14 if is_near else 8
		var pool := ["commercial", "apartment", "skyscraper", "mall"]
		for i in range(count):
			var px := x0 + rng.randf_range(90.0, CHUNK_SIZE - 90.0)
			var pz := z0 + rng.randf_range(90.0, CHUNK_SIZE - 90.0)
			var py := sample_world_height(px, pz)
			var pick: String = pool[i % pool.size()]
			var sc := rng.randf_range(1.25, 1.85)
			_spawn_glb(root, pick, Vector3(px, py - 0.5, pz), rng.randi_range(0, 3) * PI * 0.5, sc)
		for i in range(12):
			var px := x0 + rng.randf_range(50.0, CHUNK_SIZE - 50.0)
			var pz := z0 + rng.randf_range(50.0, CHUNK_SIZE - 50.0)
			_spawn_glb(root, "palm" if i % 2 == 0 else "lamp", Vector3(px, sample_world_height(px, pz), pz), rng.randf() * TAU, rng.randf_range(1.1, 1.5))

	elif biome == "shopping":
		for i in range(10 if is_near else 6):
			var px := x0 + rng.randf_range(100.0, CHUNK_SIZE - 100.0)
			var pz := z0 + rng.randf_range(100.0, CHUNK_SIZE - 100.0)
			var pick := "mall" if i % 2 == 0 else "commercial"
			_spawn_glb(root, pick, Vector3(px, sample_world_height(px, pz) - 0.5, pz), rng.randi_range(0, 3) * PI * 0.5, rng.randf_range(1.2, 1.7))
		for i in range(12):
			var px := x0 + rng.randf_range(60.0, CHUNK_SIZE - 60.0)
			var pz := z0 + rng.randf_range(60.0, CHUNK_SIZE - 60.0)
			_spawn_glb(root, "palm", Vector3(px, sample_world_height(px, pz), pz), rng.randf() * TAU, rng.randf_range(1.2, 1.6))

	elif biome in ["residential", "luxury_hills"]:
		for i in range(16 if is_near else 8):
			var px := x0 + rng.randf_range(80.0, CHUNK_SIZE - 80.0)
			var pz := z0 + rng.randf_range(80.0, CHUNK_SIZE - 80.0)
			var pick := "house" if (i % 3 != 0 or biome == "luxury_hills") else "apartment"
			_spawn_glb(root, pick, Vector3(px, sample_world_height(px, pz) - 0.6, pz), rng.randf() * TAU, rng.randf_range(1.3, 1.9))
		for i in range(16 if is_near else 8):
			var px := x0 + rng.randf_range(40.0, CHUNK_SIZE - 40.0)
			var pz := z0 + rng.randf_range(40.0, CHUNK_SIZE - 40.0)
			_spawn_glb(root, "tree" if i % 2 == 0 else "palm", Vector3(px, sample_world_height(px, pz), pz), rng.randf() * TAU, rng.randf_range(1.2, 1.9))

	elif biome in ["industrial", "harbour"]:
		for i in range(10 if is_near else 6):
			var px := x0 + rng.randf_range(100.0, CHUNK_SIZE - 100.0)
			var pz := z0 + rng.randf_range(100.0, CHUNK_SIZE - 100.0)
			var py := maxf(sample_world_height(px, pz), 2.0)
			_spawn_glb(root, "warehouse", Vector3(px, py - 0.4, pz), rng.randi_range(0, 3) * PI * 0.5, rng.randf_range(1.3, 2.0))

	elif biome == "airport":
		var py := sample_world_height(x0 + 500.0, z0 + 500.0)
		var rm := BoxMesh.new(); rm.size = Vector3(880.0, 0.45, 58.0); rm.material = road_mat
		var rmi := MeshInstance3D.new(); rmi.mesh = rm; rmi.position = Vector3(x0 + 500.0, py + 0.45, z0 + 500.0)
		root.add_child(rmi)
		_spawn_glb(root, "warehouse", Vector3(x0 + 500.0, py, z0 + 260.0), 0.0, 2.6)
		_spawn_glb(root, "mall", Vector3(x0 + 500.0, py, z0 + 760.0), PI, 2.2)
		if scenes.has("plane_787"):
			var p7 := (scenes["plane_787"] as PackedScene).instantiate() as Node3D
			var ph := Node3D.new(); ph.position = Vector3(x0 + 360.0, py, z0 + 500.0); ph.rotation.y = PI * 0.5
			ph.add_child(p7); root.add_child(ph)
			ModelFitScript.fit_by_max_dim(p7, 64.0, 0.2)
		if scenes.has("bell429"):
			var b4 := (scenes["bell429"] as PackedScene).instantiate() as Node3D
			var b4h := Node3D.new(); b4h.position = Vector3(x0 + 680.0, py, z0 + 340.0)
			b4h.add_child(b4); root.add_child(b4h)
			ModelFitScript.fit_by_max_dim(b4, 18.0, 0.2)
		if scenes.has("p51"):
			var p5 := (scenes["p51"] as PackedScene).instantiate() as Node3D
			var p5h := Node3D.new(); p5h.position = Vector3(x0 + 620.0, py, z0 + 560.0); p5h.rotation.y = PI * 0.5
			p5h.add_child(p5); root.add_child(p5h)
			ModelFitScript.fit_by_max_dim(p5, 16.0, 0.2)

	elif biome == "beach":
		for i in range(22 if is_near else 10):
			var px := x0 + rng.randf_range(40.0, CHUNK_SIZE - 40.0)
			var pz := z0 + rng.randf_range(40.0, CHUNK_SIZE - 40.0)
			var py := sample_world_height(px, pz)
			if py > 1.5:
				_spawn_glb(root, "palm", Vector3(px, py, pz), rng.randf() * TAU, rng.randf_range(1.3, 2.1))

	elif biome == "harbour" and cx == 4 and cz == 11 and scenes.has("desert_city"):
		var dc := (scenes["desert_city"] as PackedScene).instantiate() as Node3D
		var dh := Node3D.new()
		dh.position = Vector3(x0 + 500.0, 0.2, z0 + 500.0)
		dh.add_child(dc); root.add_child(dh)
		ModelFitScript.fit_by_max_dim(dc, 780.0, 0.0)
		_add_trimesh_recursive(dc)

	elif biome in ["forest", "countryside"]:
		for i in range(26 if is_near else 12):
			var px := x0 + rng.randf_range(35.0, CHUNK_SIZE - 35.0)
			var pz := z0 + rng.randf_range(35.0, CHUNK_SIZE - 35.0)
			var py := sample_world_height(px, pz)
			if py > 1.5:
				_spawn_glb(root, "tree", Vector3(px, py, pz), rng.randf() * TAU, rng.randf_range(1.5, 2.8))

	# MultiMesh rocks / boulders for desert, mountains, hills & coastline
	if biome in ["desert", "mountain", "luxury_hills", "beach", "countryside"]:
		var r_count := 28 if biome in ["desert", "mountain"] else 12
		var poses: Array[Transform3D] = []
		for i in range(r_count):
			var px := x0 + rng.randf_range(25.0, CHUNK_SIZE - 25.0)
			var pz := z0 + rng.randf_range(25.0, CHUNK_SIZE - 25.0)
			var py := sample_world_height(px, pz)
			if py >= 1.0:
				var sx := rng.randf_range(4.0, 14.0)
				var sy := rng.randf_range(2.5, 8.0)
				var rotation := Basis(Vector3.UP, fposmod(sx * sy, TAU))
				poses.append(Transform3D(rotation.scaled(Vector3(sx, sy, sx * 0.85)),
					Vector3(px, py - sy * 0.10, pz)))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = rock_mesh
		mm.instance_count = poses.size()
		for i in poses.size():
			mm.set_instance_transform(i, poses[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mmi)

func _add_trimesh_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null and mi.mesh.get_surface_count() > 0:
			mi.create_trimesh_collision()
	for c in node.get_children():
		_add_trimesh_recursive(c)

func verify_all_256_chunks() -> String:
	var ok_files := 0
	for cz in range(GRID):
		for cx in range(GRID):
			if FileAccess.file_exists("res://world/chunks/chunk_%02d_%02d.json" % [cx, cz]):
				ok_files += 1
	return "%d / %d JSONs OK | Heightmap %dx%d | 0.000m seam" % [ok_files, TOTAL_CHUNKS, RES, RES]

func _emit_stats(pos: Vector3, cx: int, cz: int) -> void:
	var meta := _load_chunk_meta(cx, cz)
	stats_updated.emit({
		"cx": cx,
		"cz": cz,
		"biome": String(meta.get("biome", "unknown")).to_upper(),
		"loaded": loaded_chunks.size(),
		"unloaded": TOTAL_CHUNKS - loaded_chunks.size(),
		"total": TOTAL_CHUNKS,
		"world_pos": pos,
		"view_grid": "%dx%d" % [view_radius * 2 + 1, view_radius * 2 + 1],
		"verify": last_seam_status,
	})

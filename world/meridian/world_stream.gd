extends Node3D

const TILE := 500.0
const HALF := 8000.0
const GRID := 32
const SIDE := 33
const STEP := TILE / 32.0
const ASSET_DIR := "res://world/meridian/assets/"
const TERRAIN := preload("res://world/meridian/terrain.gdshader")
const ROAD := preload("res://world/meridian/road.gdshader")
const WATER := preload("res://world/meridian/water.gdshader")
const GLASS_FACADE := preload("res://world/meridian/glass_facade.gdshader")
const LAMP_HALO := preload("res://world/meridian/harbor_lamp_halo.gdshader")
const BUILDING_SIZE := {
	"airport_terminal":Vector3(110,18,145), "airport_tower":Vector3(23,53,23),
	"airport_hangar":Vector3(90,20,60), "airport_jet":Vector3(30,9,30),
	"cargo_container":Vector3(12.2,2.6,2.44), "cargo_container_red":Vector3(12.2,2.6,2.44),
	"harbor_quay":Vector3(180,3.2,90), "harbor_crane":Vector3(25,55,64),
	"house_1": Vector3(25,13.2,22), "house_2": Vector3(25,13.2,22), "house_3": Vector3(25,11,22),
	"tower": Vector3(33, 65, 32), "glass": Vector3(32, 78, 33), "commercial": Vector3(35, 24, 33),
	"residential": Vector3(35, 29, 32), "house": Vector3(25, 10, 22), "warehouse": Vector3(42, 11, 34),
}

var loaded := {}
var proxies := {}
var proxy_queue: Array[Vector2i] = []
var requested: Array[Vector2i] = []
var center := Vector2i(-1, -1)
var asset_meshes := {}
var terrain_material: ShaderMaterial
var road_material: ShaderMaterial
var water_material: ShaderMaterial
var lamp_halo_material: ShaderMaterial
var lamp_halo_mesh: QuadMesh
var facade_materials := {}
var focus: Node3D


func _ready() -> void:
	terrain_material = ShaderMaterial.new()
	terrain_material.shader = TERRAIN
	for parameter: String in ["grass", "sand", "rock"]:
		terrain_material.set_shader_parameter(parameter, load(ASSET_DIR + parameter + ".png"))
	terrain_material.set_shader_parameter("grass_normal", load("res://assets/textures/grass_normal.png"))
	terrain_material.set_shader_parameter("grass_rough", load("res://assets/textures/grass_rough.png"))
	terrain_material.set_shader_parameter("sand_normal", load("res://assets/textures/sand_normal.png"))
	terrain_material.set_shader_parameter("rock_normal", load("res://assets/textures/rock_normal.png"))
	terrain_material.set_shader_parameter("pavement", load("res://assets/textures/poly_haven/concrete_pavement_diff.jpg"))
	terrain_material.set_shader_parameter("pavement_normal", load("res://assets/textures/poly_haven/concrete_pavement_nor_gl.jpg"))
	terrain_material.set_shader_parameter("pavement_rough", load("res://assets/textures/poly_haven/concrete_pavement_rough.jpg"))
	road_material = ShaderMaterial.new()
	road_material.shader = ROAD
	for parameter: String in ["asphalt", "normal_tex", "roughness_tex"]:
		road_material.set_shader_parameter(parameter, load(ASSET_DIR + parameter + ".jpg"))
	water_material = ShaderMaterial.new()
	water_material.shader = WATER
	lamp_halo_material = ShaderMaterial.new()
	lamp_halo_material.shader = LAMP_HALO
	lamp_halo_mesh = QuadMesh.new()
	lamp_halo_mesh.size = Vector2(2.6, 2.6)
	lamp_halo_mesh.material = lamp_halo_material
	_init_facade_materials()
	for key: String in ["tower", "glass", "commercial", "residential", "house", "house_1", "house_2", "house_3", "warehouse", "tree", "tree_near", "rock", "lantern", "bench", "airport_terminal", "airport_tower", "airport_hangar", "airport_jet", "cargo_container", "cargo_container_red", "harbor_quay", "harbor_crane"]:
		var scene := load(ASSET_DIR + key + ".glb") as PackedScene
		var model := scene.instantiate() as Node3D
		var pieces: Array = []
		_collect_meshes(model, Transform3D.IDENTITY, pieces)
		if key == "lantern":
			_upgrade_lantern(pieces)
		asset_meshes[key] = _merge_facades(pieces) if BUILDING_SIZE.has(key) else pieces
		model.free()


func _init_facade_materials() -> void:
	var presets := {
		"GlassCurtain": {
			"glass_deep": Color(0.032, 0.072, 0.120), "glass_sky": Color(0.20, 0.34, 0.48),
			"frame_color": Color(0.11, 0.125, 0.145), "spandrel_color": Color(0.16, 0.185, 0.215),
			"bay_width": 2.4, "floor_height": 3.85, "mullion_width": 0.06, "spandrel_ratio": 0.22,
			"lit_fraction": 0.22, "metallic_amount": 0.68, "roughness_glass": 0.07, "facade_seed": 0.1,
			"is_residential": false,
		},
		"TealGlass": {
			"glass_deep": Color(0.025, 0.088, 0.110), "glass_sky": Color(0.15, 0.36, 0.42),
			"frame_color": Color(0.15, 0.165, 0.18), "spandrel_color": Color(0.12, 0.19, 0.22),
			"bay_width": 2.2, "floor_height": 3.7, "mullion_width": 0.055, "spandrel_ratio": 0.20,
			"lit_fraction": 0.24, "metallic_amount": 0.72, "roughness_glass": 0.06, "facade_seed": 0.35,
			"is_residential": false,
		},
		"OfficeGlass": {
			"glass_deep": Color(0.045, 0.062, 0.082), "glass_sky": Color(0.22, 0.28, 0.34),
			"frame_color": Color(0.16, 0.155, 0.15), "spandrel_color": Color(0.23, 0.22, 0.20),
			"bay_width": 2.8, "floor_height": 3.75, "mullion_width": 0.07, "spandrel_ratio": 0.26,
			"lit_fraction": 0.20, "metallic_amount": 0.56, "roughness_glass": 0.09, "facade_seed": 0.55,
			"is_residential": false,
		},
		"AptGlass": {
			"glass_deep": Color(0.048, 0.064, 0.078), "glass_sky": Color(0.20, 0.26, 0.32),
			"frame_color": Color(0.24, 0.235, 0.225), "spandrel_color": Color(0.32, 0.30, 0.27),
			"bay_width": 2.5, "floor_height": 3.25, "mullion_width": 0.085, "spandrel_ratio": 0.34,
			"lit_fraction": 0.26, "metallic_amount": 0.36, "roughness_glass": 0.11, "facade_seed": 0.72,
			"is_residential": true,
		},
		"HomeGlass": {
			"glass_deep": Color(0.038, 0.055, 0.072), "glass_sky": Color(0.18, 0.25, 0.32),
			"frame_color": Color(0.76, 0.75, 0.72), "spandrel_color": Color(0.72, 0.69, 0.63),
			"bay_width": 1.8, "floor_height": 3.0, "mullion_width": 0.09, "spandrel_ratio": 0.28,
			"lit_fraction": 0.30, "metallic_amount": 0.28, "roughness_glass": 0.09, "facade_seed": 0.91,
			"is_residential": true,
		},
	}
	for mat_name: String in presets:
		var sm := ShaderMaterial.new()
		sm.shader = GLASS_FACADE
		var cfg: Dictionary = presets[mat_name]
		for k: String in cfg:
			sm.set_shader_parameter(k, cfg[k])
		facade_materials[mat_name] = sm


func _upgrade_lantern(pieces: Array) -> void:
	for piece in pieces:
		var mesh: Mesh = piece[0]
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i) as StandardMaterial3D
			if mat == null:
				continue
			if mat.resource_name.to_lower().contains("opal"):
				var globe := mat.duplicate() as StandardMaterial3D
				globe.albedo_color = Color(1.0, 0.90, 0.70)
				globe.emission_enabled = true
				globe.emission = Color(1.0, 0.76, 0.42)
				globe.emission_energy_multiplier = 2.6
				mesh.surface_set_material(i, globe)


# One draw per finish for each tile, preserving each original material and UV set.
func _merge_facades(pieces: Array) -> Array:
	var groups := {}
	for piece in pieces:
		var mesh: Mesh = piece[0]
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i)
			if not groups.has(mat):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				st.set_material(mat)
				groups[mat] = st
			groups[mat].append_from(mesh, i, piece[1])
	var result: Array = []
	for mat in groups:
		var combined: ArrayMesh = groups[mat].commit()
		if mat != null:
			var mname: String = mat.resource_name
			if mname == "DarkBase" or mname == "LobbyGlow":
				var lobby := ShaderMaterial.new()
				lobby.shader = preload("res://world/meridian/lobby.gdshader")
				combined.surface_set_material(0, lobby)
			elif facade_materials.has(mname):
				combined.surface_set_material(0, facade_materials[mname])
			elif mname.begins_with("Smoked glazing") or mname == "Reflective blue glazing":
				combined.surface_set_material(0, facade_materials["OfficeGlass"])
			elif mat is StandardMaterial3D:
				var std := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				if mname in ["Concrete", "ConcreteTrim", "StuccoConcrete", "Precast concrete"] or mname.begins_with("Precast stone"):
					std.roughness = maxf(std.roughness, 0.76)
					std.metallic = 0.0
				elif mname in ["AluFrame", "DarkSteel", "WarehouseSteel", "Brushed aluminum"]:
					std.metallic = maxf(std.metallic, 0.65)
					std.roughness = clampf(std.roughness, 0.24, 0.42)
				combined.surface_set_material(0, std)
		result.append([combined, Transform3D.IDENTITY])
	return result


func world_to_tile(position: Vector3) -> Vector2i:
	return Vector2i(clampi(floori((position.x + HALF) / TILE), 0, GRID - 1),
		clampi(floori((position.z + HALF) / TILE), 0, GRID - 1))


func place_focus(target: Node3D, immediate := false) -> void:
	focus = target
	refresh(target.global_position, immediate)


func _process(_delta: float) -> void:
	if focus != null:
		refresh(focus.global_position)
	if not requested.is_empty():
		_load_tile(requested.pop_front())
	elif not proxy_queue.is_empty():
		for i in mini(2, proxy_queue.size()):
			_load_proxy(proxy_queue.pop_front())


func refresh(position: Vector3, immediate := false) -> void:
	var destination := world_to_tile(position)
	if center == destination and not immediate:
		return
	center = destination
	var desired: Array[Vector2i] = []
	for z in range(maxi(0, center.y - 1), mini(GRID, center.y + 2)):
		for x in range(maxi(0, center.x - 1), mini(GRID, center.x + 2)):
			desired.append(Vector2i(x, z))
	for key in loaded.keys():
		if not desired.has(key):
			loaded[key].queue_free()
			loaded.erase(key)
	var horizon: Array[Vector2i] = []
	for z in range(maxi(0, center.y - 3), mini(GRID, center.y + 4)):
		for x in range(maxi(0, center.x - 3), mini(GRID, center.x + 4)):
			var key := Vector2i(x, z)
			if not desired.has(key):
				horizon.append(key)
	for key in proxies.keys():
		if not horizon.has(key):
			proxies[key].queue_free()
			proxies.erase(key)
	requested.clear()
	proxy_queue.clear()
	for key in horizon:
		if not proxies.has(key):
			proxy_queue.append(key)
	for key in desired:
		if not loaded.has(key):
			requested.append(key)
	requested.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return (a - center).length_squared() < (b - center).length_squared())
	if immediate:
		while not requested.is_empty():
			_load_tile(requested.pop_front())


func _load_proxy(key: Vector2i) -> void:
	var file := FileAccess.open("res://world/meridian/chunks/%02d_%02d.pmt" % [key.x, key.y], FileAccess.READ)
	if file == null:
		return
	file.seek(12)
	var heights := file.get_buffer(SIDE * SIDE * 4).to_float32_array()
	if heights.size() != SIDE * SIDE:
		return
	var tile := Node3D.new()
	tile.position = Vector3(key.x * TILE - HALF, 0, key.y * TILE - HALF)
	add_child(tile)
	proxies[key] = tile
	_terrain(tile, heights, 4, false)
	_ocean_plane(tile, heights)


func _load_tile(key: Vector2i) -> void:
	var file := FileAccess.open("res://world/meridian/chunks/%02d_%02d.pmt" % [key.x, key.y], FileAccess.READ)
	if file == null:
		push_error("Missing terrain chunk %s" % key)
		return
	var magic := file.get_buffer(4).get_string_from_ascii()
	var header := Vector2i(file.get_16(), file.get_16())
	var bytes := file.get_32()
	if magic != "PMT1" or header != key or file.get_length() != 12 + SIDE * SIDE * 4 + bytes:
		push_error("Invalid terrain chunk %s" % key)
		return
	var heights := file.get_buffer(SIDE * SIDE * 4).to_float32_array()
	var data = JSON.parse_string(file.get_buffer(bytes).get_string_from_utf8())
	if not data is Dictionary:
		push_error("Invalid placement data in chunk %s" % key)
		return
	var tile := Node3D.new()
	tile.name = "Tile_%02d_%02d" % [key.x, key.y]
	tile.position = Vector3(key.x * TILE - HALF, 0, key.y * TILE - HALF)
	add_child(tile)
	loaded[key] = tile
	tile.set_meta("roads", data["roads"])
	_terrain(tile, heights)
	_roads(tile, data["roads"], heights)
	_props(tile, data["buildings"], data["trees"], key)
	_landscape(tile,data.get("rocks",[]),data.get("shrubs",[]))
	var life = preload("res://world/meridian/district_life.gd").new()
	tile.add_child(life)
	life.build(data["roads"], key)
	_water(tile, heights)


func _terrain(tile: Node3D, heights: PackedFloat32Array, stride := 1, solid := true) -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var triangles := PackedInt32Array()
	var detail_side := 32 / stride + 1
	for j in range(0, SIDE, stride):
		for i in range(0, SIDE, stride):
			var index := j * SIDE + i
			var dx := heights[j * SIDE + mini(SIDE - 1, i + 1)] - heights[j * SIDE + maxi(0, i - 1)]
			var dz := heights[mini(SIDE - 1, j + 1) * SIDE + i] - heights[maxi(0, j - 1) * SIDE + i]
			vertices.append(Vector3(i * STEP, heights[index], j * STEP))
			normals.append(Vector3(-dx, 2.0 * STEP, -dz).normalized())
			if i < SIDE - 1 and j < SIDE - 1:
				var a := (j / stride) * detail_side + (i / stride)
				var b := a + detail_side
				triangles.append_array(PackedInt32Array([a, a + 1, b, a + 1, b + 1, b]))
	if not solid:
		for offset in range(detail_side-1):
			for line: Vector2i in [Vector2i(offset, offset+1),
					Vector2i(detail_side*(detail_side-1)+offset, detail_side*(detail_side-1)+offset+1),
					Vector2i(offset*detail_side,(offset+1)*detail_side),
					Vector2i(offset*detail_side+detail_side-1,(offset+1)*detail_side+detail_side-1)]:
				var index := vertices.size()
				vertices.append(vertices[line.x] - Vector3.UP * 23)
				vertices.append(vertices[line.y] - Vector3.UP * 23)
				normals.append(Vector3.UP)
				normals.append(Vector3.UP)
				triangles.append_array(PackedInt32Array([line.x,line.y,index,line.y,index+1,index]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = triangles
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var visual := _add_visual(tile, mesh, terrain_material)
	if solid:
		_add_mesh_collision(tile, mesh)
	else:
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _roads(tile: Node3D, segments: Array, heights: PackedFloat32Array) -> void:
	var shoulders := SurfaceTool.new()
	shoulders.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_shoulders := false
	var road := SurfaceTool.new()
	var bridges := SurfaceTool.new()
	road.begin(Mesh.PRIMITIVE_TRIANGLES)
	bridges.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_bridge := false
	var posts: Array[Transform3D] = []
	var piers: Array[Transform3D] = []
	for s: Array in segments:
		var a := Vector3(s[0], s[1], s[2]) - tile.position
		var b := Vector3(s[3], s[4], s[5]) - tile.position
		var axis := Vector3(b.x-a.x, 0, b.z-a.z)
		var length := axis.length()
		if length < 0.01:
			continue
		var width: float = s[6]
		var side := Vector3(-axis.z, 0, axis.x).normalized() * width * 0.5
		var points := [a + side, a - side, b + side, b - side]
		for i in 4:
			points[i].y = s[9+i]
		var family: String = s[7]
		if family not in ["bridge","city_x","city_z","runway","taxiway"]:
			for edge_pair: Vector2i in [Vector2i(0,2),Vector2i(1,3)]:
				var outward := side.normalized() * (1.0 if edge_pair.x==0 else -1.0)
				var p: Vector3=points[edge_pair.x]
				var q: Vector3=points[edge_pair.y]
				var outer_p := p+outward*16.0
				var outer_q := q+outward*16.0
				outer_p.y=_tile_height(heights,outer_p)
				outer_q.y=_tile_height(heights,outer_q)
				var shoulder_vertices := [p,outer_p,q,q,outer_p,outer_q] if edge_pair.x==0 else [p,q,outer_p,q,outer_q,outer_p]
				for vertex: Vector3 in shoulder_vertices: shoulders.add_vertex(vertex)
				has_shoulders=true

		var feature := Color(float(family.begins_with("city")), float(family == "city_x"),
			float(family == "runway"))
		var uv := [Vector2(-width/2, s[8]), Vector2(width/2, s[8]),
			Vector2(-width/2, s[8]+length), Vector2(width/2, s[8]+length)]
		for i in [0, 1, 2, 1, 3, 2]:
			road.set_normal(Vector3.UP)
			road.set_color(feature)
			road.set_uv(uv[i])
			road.set_uv2(Vector2(width, 0))
			road.add_vertex(points[i])
			if family == "bridge":
				bridges.add_vertex(points[i])
		if family == "bridge":
			has_bridge = true
			var yaw := atan2(axis.x, axis.z)
			var basis := Basis(Vector3.UP, yaw)
			for sign_value: float in [-1.0, 1.0]:
				var pos := (a+b)*0.5 + side * sign_value * 0.92 + Vector3.UP * 0.47
				posts.append(Transform3D(basis * Basis.from_scale(Vector3(0.21, 0.94, length+0.12)), pos))
			var center_point := (a+b)*0.5
			var pier_height := center_point.y - float(s[13])
			if pier_height > 2.0 and fposmod(float(s[8]), 88.0) < length:
				center_point.y -= pier_height * 0.5
				piers.append(Transform3D(basis * Basis.from_scale(Vector3(width * 0.28, pier_height, 1.65)), center_point))
	if not segments.is_empty():
		var mesh := road.commit()
		if mesh != null:
			_add_visual(tile, mesh, road_material)
			_add_mesh_collision(tile, mesh)
	if has_shoulders:
		shoulders.generate_normals()
		var shoulder_mesh := shoulders.commit()
		var shoulder_material := terrain_material.duplicate() as ShaderMaterial
		shoulder_material.set_shader_parameter("road_shoulder",true)
		_add_visual(tile,shoulder_mesh,shoulder_material)
		_add_mesh_collision(tile,shoulder_mesh)
	if has_bridge:
		bridges.commit()
		var rail := BoxMesh.new()
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.49, 0.48, 0.44)
		mat.roughness = 0.85
		rail.material = mat
		_batch(tile, rail, posts, false)
		_batch(tile, rail, piers, true)
		for transform in posts:
			_box_collision(tile, transform.origin, transform.basis.orthonormalized(),
				transform.basis.get_scale())
		for transform in piers:
			_box_collision(tile, transform.origin, transform.basis.orthonormalized(),
				transform.basis.get_scale())


func _props(tile: Node3D, structures: Array, trees: Array, key: Vector2i) -> void:
	var poses := {}
	var paths: Array[Transform3D] = []
	var fences: Array[Transform3D] = []
	var garden_trees: Array[Transform3D] = []
	for row: Array in structures:
		var model: String = row[0]
		if model == "house":
			var variant := posmod(int(row[1]*17+row[3]*31),4)
			if variant>0: model = "house_%d" % variant
		var size := Vector3(row[4],row[5],row[6])
		var origin := Vector3(row[1],row[2],row[3]) - tile.position
		var rotation := Basis(Vector3.UP,row[7])
		if not poses.has(model):
			poses[model] = []
		poses[model].append(Transform3D(rotation * Basis.from_scale(size), origin))
		if model.begins_with("house"):
			var front := rotation * Vector3(0,0,1)
			var side := rotation * Vector3.RIGHT
			paths.append(Transform3D(rotation*Basis.from_scale(Vector3(3.3,1,16)),origin+front*20+side*7+Vector3.UP*0.035))
			for sign_value in [-1,1]:
				fences.append(Transform3D(rotation*Basis.from_scale(Vector3(0.15,1.05,31)),origin+side*sign_value*22+Vector3.UP*0.53))
			garden_trees.append(Transform3D(rotation*Basis.from_scale(Vector3.ONE*0.7),origin+side*18-front*17))
		var footprint: Vector3 = BUILDING_SIZE[model] * size * Vector3(0.91, 0.94, 0.91)
		if model=="harbor_crane":
			for x: float in [-10,10]:
				for z: float in [-14,14]:
					_box_collision(tile,origin+rotation*Vector3(x,18,z),rotation,Vector3(0.9,36,0.9))
			_box_collision(tile,origin+rotation*Vector3(0,38,9),rotation,Vector3(23,4,64))
		elif model=="airport_jet":
			_box_collision(tile,origin+Vector3.UP*3.4,rotation,Vector3(3,3.2,27))
			_box_collision(tile,origin+rotation*Vector3(0,3.3,-2),rotation,Vector3(30,.3,7))
		elif model=="harbor_quay":
			_box_collision(tile,origin+Vector3.UP*1.6,rotation,Vector3(180,3.2,90))
		else:
			_box_collision(tile, origin + Vector3.UP * footprint.y * 0.5, rotation, footprint)
	if not paths.is_empty():
		var path_mesh := PlaneMesh.new()
		path_mesh.size=Vector2.ONE
		var paving := StandardMaterial3D.new()
		paving.albedo_texture=load(ASSET_DIR+"pavement.png")
		paving.roughness=0.88
		path_mesh.material=paving
		_batch(tile,path_mesh,paths,false,0,220)
		var fence_mesh := BoxMesh.new()
		fence_mesh.size=Vector3.ONE
		var fence_mat := StandardMaterial3D.new()
		fence_mat.albedo_color=Color(0.31,0.28,0.22)
		fence_mat.roughness=0.88
		fence_mesh.material=fence_mat
		_batch(tile,fence_mesh,fences,true,0,180)
		for fence: Transform3D in fences:
			_box_collision(tile,fence.origin,fence.basis.orthonormalized(),fence.basis.get_scale())
		_batch_asset(tile,"tree",garden_trees,true,0,260)
	for tree: Array in trees:
		var origin := Vector3(tree[0],tree[1],tree[2]) - tile.position
		var sx: float = tree[3]
		_box_collision(tile,origin+Vector3.UP*1.45*sx,Basis.IDENTITY,Vector3(0.28,2.9,0.28)*sx)
		if not poses.has("tree"):
			poses["tree"] = {}
		var grove := Vector2i(floori(origin.x / 85.0), floori(origin.z / 85.0))
		if not poses["tree"].has(grove):
			poses["tree"][grove] = []
		poses["tree"][grove].append(Transform3D(Basis(Vector3.UP, tree[4]) * Basis.from_scale(Vector3.ONE * sx), origin))
	var downtown := absi(key.x-16) < 3 and absi(key.y-16) < 3
	if downtown:
		var lamps: Array[Transform3D] = []
		for x in [0.0, 125.0, 250.0, 375.0]:
			for z in [16.0, 58.0, 100.0, 141.0, 183.0, 225.0, 266.0, 308.0, 350.0, 391.0, 433.0, 475.0]:
				lamps.append(Transform3D(Basis.IDENTITY, Vector3(x+11.1, 21.0, z)))
		poses["lantern"] = lamps
		tile.set_meta("lamps", lamps)
		var halos: Array[Transform3D] = []
		for lamp in lamps:
			_box_collision(tile, lamp.origin + Vector3.UP*1.5, Basis.IDENTITY, Vector3(0.22,3,0.22))
			halos.append(Transform3D(Basis.IDENTITY, lamp.origin + Vector3.UP * 5.05))
		_batch(tile, lamp_halo_mesh, halos, false, 0.0, 210.0)
	if key.y in [15, 16] and absi(key.x - 16) < 3:
		var row_x := 13.5 if key.y == 16 else TILE - 13.5
		var grove := Vector2i(0, floori(row_x / 85.0))
		if not poses.has("tree"):
			poses["tree"] = {}
		var street_benches: Array[Transform3D] = []
		for along: float in [29.0, 73.0, 145.0, 212.0, 279.0, 331.0, 397.0, 466.0]:
			grove.x = floori(along / 85.0)
			if not poses["tree"].has(grove):
				poses["tree"][grove] = []
			var at := Vector3(along, 21.0, row_x)
			poses["tree"][grove].append(Transform3D(Basis(Vector3.UP, along * 0.37), at))
			if fposmod(along, 2.0) > 0.0:
				var bench_at := at + Vector3(5.2,0,0)
				street_benches.append(Transform3D(Basis(Vector3.UP, PI if key.y == 16 else 0.0), bench_at))
			_box_collision(tile, at+Vector3.UP*1.37, Basis.IDENTITY, Vector3(0.38,2.74,0.38))
		poses["bench"] = street_benches
	for label: String in poses:
		if label == "tree":
			for group: Array in poses[label].values():
				_batch_asset(tile, "tree_near", group, true, 0.0, 76.0)
				_batch_asset(tile, "tree", group, false, 76.0, 350.0)
			continue
		_batch_asset(tile, label, poses[label], label != "lantern", 0.0, 410.0 if label in ["lantern","bench"] else 0.0)


func _batch_asset(tile: Node3D, label: String, poses: Array, shadows: bool,
		start_distance := 0.0, end_distance := 0.0) -> void:
	for piece: Array in asset_meshes[label]:
		var xf: Transform3D = piece[1]
		var instances: Array[Transform3D] = []
		for pose: Transform3D in poses:
			instances.append(pose * xf)
		_batch(tile, piece[0], instances, shadows, start_distance, end_distance)


func _collect_meshes(node: Node, parent: Transform3D, result: Array) -> void:
	var current := parent
	if node is Node3D:
		current = parent * (node as Node3D).transform
	if node is MeshInstance3D and node.mesh != null:
		result.append([node.mesh, current])
	for child in node.get_children():
		_collect_meshes(child, current, result)


func _batch(tile: Node3D, mesh: Mesh, transforms: Array, shadows: bool,
		start_distance := 0.0, end_distance := 0.0) -> void:
	if transforms.is_empty():
		return
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = transforms.size()
	for i in transforms.size():
		batch.set_instance_transform(i, transforms[i])
	var visual := MultiMeshInstance3D.new()
	visual.multimesh = batch
	visual.lod_bias = 0.67
	visual.visibility_range_begin = start_distance
	visual.visibility_range_end = end_distance
	visual.visibility_range_begin_margin = 4.0 if start_distance > 0.0 else 0.0
	visual.visibility_range_end_margin = 4.0 if end_distance > 0.0 else 0.0
	if not shadows:
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tile.add_child(visual)


func _add_visual(tile: Node3D, mesh: Mesh, material: Material) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material
	tile.add_child(visual)
	return visual


func _add_mesh_collision(tile: Node3D, mesh: Mesh) -> void:
	var shape := mesh.create_trimesh_shape()
	shape.backface_collision = true
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	tile.add_child(body)


func _box_collision(tile: Node3D, origin: Vector3, rotation: Basis, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.transform = Transform3D(rotation, origin)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	tile.add_child(body)


func _ocean_plane(tile: Node3D, heights: PackedFloat32Array) -> void:
	var minimum := 999.0
	for value in heights:
		minimum = minf(minimum, value)
	if minimum < 0.0:
		var sea := PlaneMesh.new()
		sea.size = Vector2(TILE, TILE)
		var visual := _add_visual(tile, sea, water_material)
		visual.position = Vector3(TILE*0.5, 0.0, TILE*0.5)
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _water(tile: Node3D, heights: PackedFloat32Array) -> void:
	_ocean_plane(tile, heights)
	var lower_z := maxf(tile.position.z, -2560)
	var upper_z := minf(tile.position.z + TILE, 6320)
	if lower_z >= upper_z:
		return
	var strip := SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_water := false
	var previous := Vector3.INF
	for i in range(26):
		var z := lerpf(lower_z, upper_z, float(i)/25)
		var x := 4700.0 - 0.18*(z+2300.0) + 295.0*sin((z+2300.0)/1050.0)
		var point := Vector3(x, 21.0, z) - tile.position
		if x >= tile.position.x - 55.0 and x < tile.position.x + TILE + 55.0 and previous != Vector3.INF:
			var left := Vector3(48.5,0,0)
			for vertex in [previous-left, previous+left, point-left, previous+left, point+left, point-left]:
				strip.set_normal(Vector3.UP)
				strip.add_vertex(vertex)
			has_water = true
		previous = point
	if has_water:
		var visual := _add_visual(tile, strip.commit(), water_material)
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if tile.position.x <= 4760 and tile.position.x + TILE > 4760 and tile.position.z <= -2350 and tile.position.z + TILE > -2350:
		var lake := CylinderMesh.new()
		lake.top_radius = 660.0
		lake.bottom_radius = 660.0
		lake.height = 0.08
		lake.radial_segments = 72
		var surface := _add_visual(tile, lake, water_material)
		surface.position = Vector3(4760,21.0,-2350) - tile.position
		surface.scale.z = 0.72
		surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _tile_height(heights: PackedFloat32Array, point: Vector3) -> float:
	var fx := clampf(point.x/STEP,0,32)
	var fz := clampf(point.z/STEP,0,32)
	var x := mini(31,int(fx))
	var z := mini(31,int(fz))
	var u := fx-x
	var v := fz-z
	var base := z*33+x
	if u+v<=1:
		return heights[base]+(heights[base+1]-heights[base])*u+(heights[base+33]-heights[base])*v
	return heights[base+34]+(heights[base+33]-heights[base+34])*(1-u)+(heights[base+1]-heights[base+34])*(1-v)

func _landscape(tile: Node3D, rocks: Array, shrubs: Array) -> void:
	for category in [["rock",rocks],["tree",shrubs]]:
		var instances: Array[Transform3D]=[]
		for row: Array in category[1]:
			var at:=Vector3(row[0],row[1],row[2])-tile.position
			instances.append(Transform3D(Basis(Vector3.UP,row[4])*Basis.from_scale(Vector3.ONE*row[3]),at))
			if category[0]=="rock":
				_box_collision(tile,at,Basis(Vector3.UP,row[4]),Vector3(2.0,1.2,1.7)*float(row[3]))
		_batch_asset(tile,category[0],instances,true,0,230)

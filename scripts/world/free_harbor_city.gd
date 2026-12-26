extends Node3D

const ModelFitScript := preload("res://scripts/systems/model_fit.gd")

const BLOCK := 38.0
const GRID := 11          # 11x11 = 418m dense multi-district city core
const ROAD_W := 14.0
const WORLD := BLOCK * GRID
const WORLD_HALF := WORLD * 0.5
const LAND_HALF := WORLD_HALF + 260.0

var mat_road: StandardMaterial3D
var mat_sidewalk: StandardMaterial3D
var mat_grass: StandardMaterial3D
var mat_sand: StandardMaterial3D
var mat_yellow: StandardMaterial3D
var mat_white: StandardMaterial3D
var mat_roof: StandardMaterial3D
var mat_dark_steel: StandardMaterial3D
var mat_brick: StandardMaterial3D
var mat_conc_light: StandardMaterial3D
var mat_conc_warm: StandardMaterial3D
var mat_glass: ShaderMaterial

var scene_palm: PackedScene
var scene_tree: PackedScene
var scene_lamp: PackedScene
var scene_787: PackedScene
var scene_bh: PackedScene

func _ready() -> void:
	_init_materials()
	_preload_props()
	_build_ocean_and_land()
	_build_city_grid()
	_build_airport_island()
	_build_seawalls()

func _load_tex(primary: String, fallback: String) -> Texture2D:
	if ResourceLoader.exists(primary):
		return load(primary)
	return load(fallback)

func _init_materials() -> void:
	mat_road = StandardMaterial3D.new()
	mat_road.albedo_texture = _load_tex("res://assets/imported_open_assets/textures/road.png", "res://assets/textures/asphalt_albedo.png")
	mat_road.roughness_texture = load("res://assets/textures/asphalt_rough.png")
	mat_road.normal_enabled = true
	mat_road.normal_texture = load("res://assets/textures/asphalt_normal.png")
	mat_road.uv1_triplanar = true
	mat_road.uv1_world_triplanar = true
	mat_road.uv1_scale = Vector3(0.08, 0.08, 0.08)

	mat_sidewalk = StandardMaterial3D.new()
	mat_sidewalk.albedo_color = Color(0.82, 0.80, 0.76)
	mat_sidewalk.albedo_texture = _load_tex("res://assets/imported_open_assets/textures/footpath.png", "res://assets/textures/sidewalk_albedo.png")
	mat_sidewalk.roughness = 0.84
	mat_sidewalk.uv1_triplanar = true
	mat_sidewalk.uv1_world_triplanar = true
	mat_sidewalk.uv1_scale = Vector3(0.16, 0.16, 0.16)

	mat_grass = StandardMaterial3D.new()
	mat_grass.albedo_texture = load("res://assets/textures/grass_albedo.png")
	mat_grass.roughness = 0.90
	mat_grass.uv1_triplanar = true
	mat_grass.uv1_world_triplanar = true
	mat_grass.uv1_scale = Vector3(0.05, 0.05, 0.05)

	mat_sand = StandardMaterial3D.new()
	mat_sand.albedo_texture = load("res://assets/textures/sand_albedo.png")
	mat_sand.roughness = 0.88
	mat_sand.uv1_triplanar = true
	mat_sand.uv1_world_triplanar = true
	mat_sand.uv1_scale = Vector3(0.04, 0.04, 0.04)

	mat_yellow = StandardMaterial3D.new()
	mat_yellow.albedo_color = Color(0.95, 0.78, 0.12)
	mat_yellow.roughness = 0.65

	mat_white = StandardMaterial3D.new()
	mat_white.albedo_color = Color(0.92, 0.92, 0.90)
	mat_white.roughness = 0.7

	mat_brick = _make_pbr_arch("Bricks051", Color(0.92, 0.82, 0.76), 0.16)
	mat_conc_light = _make_pbr_arch("Concrete034", Color(0.86, 0.85, 0.82), 0.14)
	mat_conc_warm = _make_pbr_arch("Concrete034", Color(0.84, 0.77, 0.68), 0.14)

	mat_roof = StandardMaterial3D.new()
	mat_roof.albedo_color = Color(0.24, 0.26, 0.28)
	mat_roof.roughness = 0.72

	mat_dark_steel = StandardMaterial3D.new()
	mat_dark_steel.albedo_color = Color(0.14, 0.16, 0.20)
	mat_dark_steel.roughness = 0.35
	mat_dark_steel.metallic = 0.75

	mat_glass = ShaderMaterial.new()
	if ResourceLoader.exists("res://shaders/architectural_glass.gdshader"):
		mat_glass.shader = load("res://shaders/architectural_glass.gdshader")

func _make_pbr_arch(asset: String, tint: Color, uv_scale: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	var base := "res://assets/imported_open_assets/textures/architecture/%s_1K-JPG_" % asset
	if ResourceLoader.exists(base + "Color.jpg"):
		m.albedo_texture = load(base + "Color.jpg")
	if ResourceLoader.exists(base + "NormalGL.jpg"):
		m.normal_enabled = true
		m.normal_texture = load(base + "NormalGL.jpg")
		m.normal_scale = 0.45 if asset == "Concrete034" else 0.7
	if ResourceLoader.exists(base + "Roughness.jpg"):
		m.roughness_texture = load(base + "Roughness.jpg")
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * uv_scale
	m.roughness = 0.82
	return m

func _preload_props() -> void:
	if ResourceLoader.exists("res://assets/environment/palm_tree.glb"):
		scene_palm = load("res://assets/environment/palm_tree.glb")
	if ResourceLoader.exists("res://assets/environment/tree_city.glb"):
		scene_tree = load("res://assets/environment/tree_city.glb")
	if ResourceLoader.exists("res://assets/environment/street_lamp.glb"):
		scene_lamp = load("res://assets/environment/street_lamp.glb")
	if ResourceLoader.exists("res://assets/imported_open_assets/vehicles/plane_787/scene.gltf"):
		scene_787 = load("res://assets/imported_open_assets/vehicles/plane_787/scene.gltf")
	if ResourceLoader.exists("res://assets/imported_open_assets/vehicles/blackhawk/scene.gltf"):
		scene_bh = load("res://assets/imported_open_assets/vehicles/blackhawk/scene.gltf")

func _add_solid_box(pos: Vector3, size: Vector3, mat: Material, cast_sh: bool = false) -> MeshInstance3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)

	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sb.add_child(mi)
	add_child(sb)
	return mi

func _build_ocean_and_land() -> void:
	# Shimmering animated Pacific Ocean surrounding the entire city & airport island
	var pm := PlaneMesh.new()
	pm.size = Vector2(3600, 3600)
	pm.subdivide_width = 24
	pm.subdivide_depth = 24
	var omat := ShaderMaterial.new()
	omat.shader = load("res://shaders/ocean_socal.gdshader")
	pm.material = omat
	var omi := MeshInstance3D.new()
	omi.mesh = pm
	omi.position = Vector3(0, -1.6, 0)
	omi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(omi)

	# Solid sandy coastal beach shelf
	_add_solid_box(Vector3(0, -0.95, 0), Vector3(LAND_HALF * 2.0 + 48.0, 1.0, LAND_HALF * 2.0 + 48.0), mat_sand)
	# Solid green wilderness outer ring
	_add_solid_box(Vector3(0, -0.52, 0), Vector3(LAND_HALF * 2.0, 0.9, LAND_HALF * 2.0), mat_grass)
	# Solid asphalt city core foundation (y top = 0.0)
	_add_solid_box(Vector3(0, -0.25, 0), Vector3(WORLD + ROAD_W, 0.5, WORLD + ROAD_W), mat_road)

func _build_city_grid() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261223
	var pad_w := BLOCK - ROAD_W  # 24m x 24m buildable sidewalk pad per block

	# Center line stripes along the main X=0 and Z=0 avenues
	for s in range(-int(WORLD_HALF), int(WORLD_HALF), 12):
		_add_flat_strip(Vector3(s + 3.0, 0.02, 0.0), Vector3(6.0, 0.02, 0.25), mat_yellow)
		_add_flat_strip(Vector3(0.0, 0.02, s + 3.0), Vector3(0.25, 0.02, 6.0), mat_yellow)

	var glass_transforms: Array[Transform3D] = []
	var frame_transforms: Array[Transform3D] = []

	for gz in range(GRID):
		for gx in range(GRID):
			var cx := (gx - int(GRID / 2.0)) * BLOCK
			var cz := (gz - int(GRID / 2.0)) * BLOCK

			# Keep the central spawn intersection (0,0) clear for player, Apex GT & McLaren!
			if gx == 5 and gz == 5:
				continue

			# Raised sidewalk pad (solid collision, y top = 0.16)
			_add_solid_box(Vector3(cx, 0.08, cz), Vector3(pad_w, 0.16, pad_w), mat_sidewalk)

			# Park plaza block for the Mission Contact NPC (-22, 22)
			if (gx == 4 and gz == 6) or (gx == 6 and gz == 4):
				_add_flat_strip(Vector3(cx, 0.175, cz), Vector3(pad_w - 2.5, 0.03, pad_w - 2.5), mat_grass)
				for ti in range(3):
					var tx := cx + rng.randf_range(-7.5, 7.5)
					var tz := cz + rng.randf_range(-7.5, 7.5)
					_spawn_prop(scene_tree if ti % 2 == 0 else scene_palm, Vector3(tx, 0.16, tz), rng.randf() * TAU, rng.randf_range(0.95, 1.3))
				continue

			# Street-corner palm/lamp accents on select blocks
			if (gx + gz) % 2 == 0:
				_spawn_prop(scene_palm, Vector3(cx + pad_w * 0.44, 0.16, cz + pad_w * 0.44), rng.randf() * TAU, rng.randf_range(0.85, 1.15))
				_spawn_prop(scene_lamp, Vector3(cx - pad_w * 0.45, 0.16, cz - pad_w * 0.45), 0.0, 1.0)

			# Architectural height profile: tall skyscraper downtown -> mid-rise -> low-rise outskirts!
			var dist_center := Vector2(cx, cz).length()
			var b_h := 0.0
			var mat_body: Material = mat_conc_light
			if dist_center < 90.0:
				b_h = rng.randf_range(44.0, 86.0)
				mat_body = mat_conc_light if (gx + gz) % 2 == 0 else mat_dark_steel
			elif dist_center < 155.0:
				b_h = rng.randf_range(18.0, 42.0)
				mat_body = mat_brick if (gx + gz) % 2 == 0 else mat_conc_warm
			else:
				b_h = rng.randf_range(9.0, 20.0)
				mat_body = mat_conc_warm if (gx % 2 == 0) else mat_brick

			var b_w := rng.randf_range(15.5, 19.5)
			var b_d := rng.randf_range(15.5, 19.5)
			# Solid building mass with collision!
			_add_solid_box(Vector3(cx, 0.16 + b_h * 0.5, cz), Vector3(b_w, b_h, b_d), mat_body, true)
			# Rooftop parapet/penthouse detail
			frame_transforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3(b_w + 0.5, 0.7, b_d + 0.5)), Vector3(cx, 0.16 + b_h + 0.35, cz)))
			frame_transforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3(b_w * 0.36, 2.4, b_d * 0.36)), Vector3(cx, 0.16 + b_h + 1.4, cz)))

			# Recessed architectural glass curtain panels on all 4 facades (batched in MultiMesh!)
			var g_h := maxf(b_h - 4.0, 4.0)
			glass_transforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3(b_w - 1.6, g_h, 0.25)), Vector3(cx, 0.16 + 2.8 + g_h * 0.5, cz + b_d * 0.5 + 0.04)))
			glass_transforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3(b_w - 1.6, g_h, 0.25)), Vector3(cx, 0.16 + 2.8 + g_h * 0.5, cz - b_d * 0.5 - 0.04)))
			glass_transforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.25, g_h, b_d - 1.6)), Vector3(cx + b_w * 0.5 + 0.04, 0.16 + 2.8 + g_h * 0.5, cz)))
			glass_transforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.25, g_h, b_d - 1.6)), Vector3(cx - b_w * 0.5 - 0.04, 0.16 + 2.8 + g_h * 0.5, cz)))

	_spawn_multimesh_boxes(glass_transforms, mat_glass, false)
	_spawn_multimesh_boxes(frame_transforms, mat_dark_steel, false)

func _build_airport_island() -> void:
	# Connected Airport Island south of the city (just like Free Harbor!)
	_add_solid_box(Vector3(82.0, -0.35, 340.0), Vector3(22.0, 0.7, 260.0), mat_road)        # Causeway
	_add_solid_box(Vector3(140.0, -0.5, 560.0), Vector3(220.0, 1.0, 320.0), mat_grass)      # Island
	_add_solid_box(Vector3(110.0, 0.05, 560.0), Vector3(24.0, 0.15, 290.0), mat_road)       # Main Runway
	_add_solid_box(Vector3(195.0, 0.05, 540.0), Vector3(14.0, 0.15, 240.0), mat_road)       # Secondary Runway
	_add_solid_box(Vector3(165.0, 4.5, 440.0), Vector3(52.0, 9.0, 26.0), mat_conc_light, true) # Terminal

	# Helipad circle + parked Black Hawk + Boeing 787 Dreamliner
	_add_flat_strip(Vector3(190.0, 0.16, 480.0), Vector3(20.0, 0.06, 20.0), mat_dark_steel)
	if scene_787 != null:
		var p7 := scene_787.instantiate() as Node3D
		var ph := Node3D.new(); ph.position = Vector3(110.0, 0.12, 560.0)
		ph.add_child(p7); add_child(ph)
		ModelFitScript.fit_by_max_dim(p7, 54.0, 0.1)
	if scene_bh != null:
		var bh := scene_bh.instantiate() as Node3D
		var bhh := Node3D.new(); bhh.position = Vector3(190.0, 0.2, 480.0)
		bhh.add_child(bh); add_child(bhh)
		ModelFitScript.fit_by_max_dim(bh, 16.0, 0.1)

func _build_seawalls() -> void:
	# Concrete perimeter barriers along the city/island coastline so cars never fall off!
	var wh := LAND_HALF - 2.0
	_add_solid_box(Vector3(0, 0.7, -wh), Vector3(wh * 2.0, 1.8, 2.5), mat_conc_light)
	_add_solid_box(Vector3(-wh, 0.7, 0), Vector3(2.5, 1.8, wh * 2.0), mat_conc_light)
	_add_solid_box(Vector3(wh, 0.7, 0), Vector3(2.5, 1.8, wh * 2.0), mat_conc_light)

func _add_flat_strip(pos: Vector3, size: Vector3, mat: Material) -> void:
	var bm := BoxMesh.new(); bm.size = size; bm.material = mat
	var mi := MeshInstance3D.new(); mi.mesh = bm; mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _spawn_prop(sc: PackedScene, pos: Vector3, yaw: float, s: float) -> void:
	if sc == null:
		return
	var inst := sc.instantiate() as Node3D
	inst.position = pos
	inst.rotation.y = yaw
	inst.scale = Vector3.ONE * s
	add_child(inst)

func _spawn_multimesh_boxes(transforms: Array[Transform3D], mat: Material, shadow: bool) -> void:
	if transforms.is_empty():
		return
	var bm := BoxMesh.new(); bm.size = Vector3.ONE; bm.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = bm
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

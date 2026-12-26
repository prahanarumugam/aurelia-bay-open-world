extends Node3D

const ModelFitScript := preload("res://scripts/systems/model_fit.gd")
const HarborCityArt := preload("res://scripts/world/harbor_city_art.gd")
const HarborCoast := preload("res://scripts/world/harbor_coast.gd")
const HarborOutskirts := preload("res://scripts/world/harbor_outskirts.gd")
const APRON_SHADER := preload("res://shaders/harbor_apron.gdshader")
const DEFAULT_CITY_PATH := "res://assets/defy_assets/maps/city_prisma_3d/city_prisma_3d.gltf"
const MIN_GROUND_SPAN := 520.0
const SEAWALL_HEIGHT := 3.25
const SEAWALL_WIDTH := 1.4

@export var city_path: String = DEFAULT_CITY_PATH
@export var target_span: float = 340.0

func _ready() -> void:
	var ground_span := maxf(MIN_GROUND_SPAN, target_span + 12.0)
	_build_safety_ground_and_ocean(ground_span)
	_build_seawall(ground_span)
	_load_city()
	_add_asia_landmark()
	if city_path == DEFAULT_CITY_PATH:
		HarborCoast.build(self, ground_span * 0.5)
		HarborOutskirts.populate(self, target_span * 0.5, ground_span * 0.5)

func _build_safety_ground_and_ocean(ground_span: float) -> void:
	# Shimmering Pacific Ocean below the city
	var pm := PlaneMesh.new()
	pm.size = Vector2(2800, 2800)
	pm.subdivide_width = 24
	pm.subdivide_depth = 24
	var omat := ShaderMaterial.new()
	omat.shader = load("res://shaders/ocean_socal.gdshader")
	pm.material = omat
	var omi := MeshInstance3D.new()
	omi.mesh = pm
	omi.position = Vector3(0, -1.8, 0)
	omi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(omi)

	var sb := StaticBody3D.new()
	sb.name = "HarborGround"
	sb.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(ground_span, 1.0, ground_span)
	cs.shape = bs
	cs.position = Vector3(0, -0.5, 0)
	sb.add_child(cs)

	var gm := BoxMesh.new()
	gm.size = Vector3(ground_span, 0.2, ground_span)
	var gmat := ShaderMaterial.new()
	gmat.shader = APRON_SHADER
	gmat.set_shader_parameter("tarmac", load("res://assets/textures/poly_haven/asphalt_03_diff.jpg"))
	gmat.set_shader_parameter("grass", preload("res://assets/textures/grass_albedo.png"))
	gmat.set_shader_parameter("sand", preload("res://assets/textures/sand_albedo.png"))
	gmat.set_shader_parameter("core_half", target_span * 0.5)
	gmat.set_shader_parameter("edge", ground_span * 0.5)
	gm.material = gmat
	var gmi := MeshInstance3D.new()
	gmi.mesh = gm
	gmi.position = Vector3(0, -0.11, 0)
	gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sb.add_child(gmi)
	add_child(sb)

func _build_seawall(span: float) -> void:
	var wall_material := StandardMaterial3D.new()
	wall_material.albedo_texture = preload("res://assets/textures/concrete_albedo.png")
	wall_material.albedo_color = Color(0.73, 0.71, 0.66)
	wall_material.roughness = 0.92
	wall_material.uv1_triplanar = true
	wall_material.uv1_world_triplanar = true
	wall_material.uv1_scale = Vector3.ONE * 0.24

	var cap := StandardMaterial3D.new()
	cap.albedo_color = Color(0.63, 0.60, 0.52)
	cap.roughness = 0.92
	var perimeter := Node3D.new()
	perimeter.name = "HarborSeawall"
	add_child(perimeter)

	for side in range(4):
		var wall := StaticBody3D.new()
		wall.name = ["South", "East", "North", "West"][side]
		wall.collision_layer = 1
		wall.rotation.y = side * PI * 0.5
		wall.position = wall.basis.z * (span * 0.5 - SEAWALL_WIDTH * 0.5)
		perimeter.add_child(wall)
		var box := BoxShape3D.new()
		box.size = Vector3(span, SEAWALL_HEIGHT + 0.5, SEAWALL_WIDTH)
		var collision := CollisionShape3D.new()
		collision.shape = box
		collision.position.y = (SEAWALL_HEIGHT - 0.5) * 0.5
		wall.add_child(collision)

		var concrete := BoxMesh.new()
		concrete.size = Vector3(span, SEAWALL_HEIGHT - 0.28 + 0.5, SEAWALL_WIDTH - 0.12)
		concrete.material = wall_material
		var visual := MeshInstance3D.new()
		visual.mesh = concrete
		visual.position.y = (SEAWALL_HEIGHT - 0.28 - 0.5) * 0.5
		wall.add_child(visual)

		var coping := BoxMesh.new()
		coping.size = Vector3(span, 0.28, SEAWALL_WIDTH)
		coping.material = cap
		var top := MeshInstance3D.new()
		top.mesh = coping
		top.position.y = SEAWALL_HEIGHT - 0.14
		wall.add_child(top)

func _load_city() -> void:
	if not ResourceLoader.exists(city_path):
		push_error("City model missing: " + city_path)
		return
	var sc := load(city_path) as PackedScene
	if sc == null:
		return
	var inst := sc.instantiate() as Node3D
	add_child(inst)
	ModelFitScript.fit_by_max_dim(inst, target_span, 0.0)
	var replaced: Array[MeshInstance3D] = []
	if city_path == DEFAULT_CITY_PATH:
		replaced = HarborCityArt.apply(inst, target_span)
	_add_collisions_recursive(inst, replaced)

func _add_collisions_recursive(node: Node, replaced: Array[MeshInstance3D] = []) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if not replaced.has(mi) and mi.mesh != null and mi.mesh.get_surface_count() > 0:
			var trimesh := mi.mesh.create_trimesh_shape()
			if trimesh != null:
				trimesh.backface_collision = true
				var body := StaticBody3D.new()
				var collision := CollisionShape3D.new()
				collision.shape = trimesh
				body.add_child(collision)
				mi.add_child(body)
	for c in node.get_children():
		_add_collisions_recursive(c, replaced)

func _add_asia_landmark() -> void:
	var p := "res://assets/defy_assets/buildings/asia_building.glb"
	if not ResourceLoader.exists(p):
		return
	var sc := load(p) as PackedScene
	if sc == null:
		return
	var holder := Node3D.new()
	holder.position = Vector3(88.0, 0.0, -76.0)
	var inst := sc.instantiate() as Node3D
	holder.add_child(inst)
	add_child(holder)
	ModelFitScript.fit_by_height(inst, 46.0, 0.0)
	_add_collisions_recursive(inst)

extends RefCounted

const ANCHORS := preload("res://scripts/world/harbor_street_anchors.gd")
const DETAIL := preload("res://scripts/world/harbor_detail.gd")
const STREET_SHADER := preload("res://shaders/harbor_street.gdshader")
const FACADE_SHADER := preload("res://shaders/harbor_facade.gdshader")
const CITY_TEXTURES := "res://assets/defy_assets/maps/city_prisma_3d/textures/"
const ARCH_TEXTURES := "res://assets/imported_open_assets/textures/architecture/"
const PBR := "res://assets/textures/poly_haven/"
const TREE_NEAR := preload("res://assets/environment/city_detail/street_tree_near.glb")
const TREE_FAR := preload("res://assets/environment/city_detail/street_tree_far.glb")
const COAST_SCRUB := preload("res://assets/environment/city_detail/coastal_scrub.glb")
const COAST_ROCK := preload("res://assets/environment/city_detail/coastal_rock.glb")
const PROP_MESHES := {
	&"HarborLanterns": preload("res://assets/environment/harbor_streets/harbor_lantern.glb"),
	&"OakBenches": preload("res://assets/environment/harbor_streets/oak_bench.glb"),
	&"NewsBoxes": preload("res://assets/environment/harbor_streets/news_box.glb"),
}
const SHOPFRONT := preload("res://assets/environment/harbor_streets/bay_mercantile.glb")


static func apply(city: Node3D, target_span: float) -> Array[MeshInstance3D]:
	var meshes := city.find_children("*", "MeshInstance3D")
	var road := city.find_child("Object_2") as MeshInstance3D
	var towers := city.find_child("Object_7") as MeshInstance3D
	if road == null or towers == null:
		return []

	var street_material := ShaderMaterial.new()
	street_material.shader = STREET_SHADER
	street_material.set_shader_parameter("city_atlas", load(CITY_TEXTURES + "Material_baseColor.png"))
	street_material.set_shader_parameter("asphalt_color", load(PBR + "asphalt_03_diff.jpg"))
	street_material.set_shader_parameter("asphalt_normal", load(PBR + "asphalt_03_nor_gl.jpg"))
	street_material.set_shader_parameter("asphalt_roughness", load(PBR + "asphalt_03_rough.jpg"))
	street_material.set_shader_parameter("asphalt_macro", load(PBR + "aerial_asphalt_01_diff.jpg"))
	street_material.set_shader_parameter("grass_color", preload("res://assets/textures/grass_albedo.png"))
	road.material_override = street_material
	road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	towers.material_override = _facade("Concrete034", true)

	var brick := _facade("Bricks051", false)
	var sidewalk := StandardMaterial3D.new()
	sidewalk.albedo_texture = load(PBR + "concrete_pavement_diff.jpg")
	sidewalk.albedo_color = Color(0.84, 0.83, 0.78)
	sidewalk.roughness = 0.87
	sidewalk.normal_enabled = true
	sidewalk.normal_scale = 0.42
	sidewalk.normal_texture = load(PBR + "concrete_pavement_nor_gl.jpg")
	sidewalk.roughness_texture = load(PBR + "concrete_pavement_rough.jpg")
	sidewalk.uv1_triplanar = true
	sidewalk.uv1_world_triplanar = true
	sidewalk.uv1_scale = Vector3.ONE * 0.38

	var replaced: Array[MeshInstance3D] = []
	var low_rises: Array[MeshInstance3D] = []
	for mesh: MeshInstance3D in meshes:
		match mesh.name:
			&"Object_4":
				mesh.material_override = sidewalk
			&"Object_3", &"Object_5", &"Object_6":
				mesh.material_override = brick
				low_rises.append(mesh)
			&"Object_8", &"Object_9", &"Object_10", &"Object_11", &"Object_12", &"Object_13", &"Object_14", &"Object_15":
				mesh.hide()
				replaced.append(mesh)

	var parent := city.get_parent() as Node3D
	_add_street_props(parent, road, target_span / 340.0)
	DETAIL.add_architecture(parent, towers, low_rises)
	_add_landscaping(parent, target_span)
	return replaced


static func _facade(material_name: String, atlas: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FACADE_SHADER
	var prefix := ARCH_TEXTURES + material_name + "_1K-JPG_"
	mat.set_shader_parameter("masonry_color", load(prefix + "Color.jpg"))
	mat.set_shader_parameter("masonry_normal", load(prefix + "NormalGL.jpg"))
	mat.set_shader_parameter("masonry_roughness", load(prefix + "Roughness.jpg"))
	mat.set_shader_parameter("window_atlas", load(CITY_TEXTURES + "Material_4_baseColor.png"))
	mat.set_shader_parameter("roof_color", load(ARCH_TEXTURES + "RoofingTiles010_1K-JPG_Color.jpg"))
	mat.set_shader_parameter("has_window_atlas", atlas)
	mat.set_shader_parameter("panel_color", load(PBR + "concrete_tile_facade_diff.jpg"))
	mat.set_shader_parameter("panel_normal", load(PBR + "concrete_tile_facade_nor_gl.jpg"))
	mat.set_shader_parameter("panel_roughness", load(PBR + "concrete_tile_facade_rough.jpg"))
	return mat


static func _add_street_props(parent: Node3D, source: MeshInstance3D, map_scale: float) -> void:
	var props := Node3D.new()
	props.name = "HarborStreetProps"
	parent.add_child(props)
	var street_collision := Node3D.new()
	street_collision.name = "StreetPropCollision"
	props.add_child(street_collision)

	var tree_shape := CylinderShape3D.new()
	tree_shape.radius = 0.28 * map_scale
	tree_shape.height = 3.2 * map_scale
	var lantern_shape := CylinderShape3D.new()
	lantern_shape.radius = 0.17 * map_scale
	lantern_shape.height = 5.5 * map_scale
	var rng := RandomNumberGenerator.new()
	rng.seed = 271486
	var trees: Array[Transform3D] = []
	for anchor: Vector3 in ANCHORS.TREES:
		var position := props.to_local(source.to_global(anchor))
		var scale := Vector3(1.0, rng.randf_range(0.88, 1.1), 1.0) * map_scale
		trees.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(scale), position))
		_add_collision(street_collision, tree_shape, position + Vector3.UP * tree_shape.height * 0.5)
	var lamps: Array[Transform3D] = []
	for anchor: Vector4 in ANCHORS.LANTERNS:
		var position := props.to_local(source.to_global(Vector3(anchor.x, anchor.y, anchor.z)))
		var lantern_pose := Transform3D(Basis(Vector3.UP, anchor.w).scaled(Vector3.ONE * map_scale), position)
		lamps.append(lantern_pose)
		var emitter := Marker3D.new()
		emitter.position = lantern_pose * Vector3(0.0, 6.14, 1.07)
		emitter.add_to_group("harbor_lamp_emitter")
		props.add_child(emitter)
		_add_collision(street_collision, lantern_shape, position + Vector3.UP * lantern_shape.height * 0.5)
	DETAIL.batch_scene(props, &"StreetTrees", TREE_NEAR, trees, 19.0, 0.0, 36.0, false)
	DETAIL.batch_scene(props, &"StreetTreesFar", TREE_FAR, trees, 19.0, 36.0, 0.0, false)
	DETAIL.batch_scene(props, &"StreetTreeShadows", TREE_FAR, trees, 22.0, 0.0, 79.0, true, true)
	_batch_props(props, &"HarborLanterns", lamps)

	# Ground positions are sampled from the two sidewalks beside the main boulevard.
	_add_furniture(props, street_collision, &"OakBenches", [
		Vector4(-10.9, 1.02, -17.7, 0.486), Vector4(17.5, 1.02, -4.15, -2.656),
	], Vector3(1.86, 0.96, 0.61), map_scale)
	_add_furniture(props, street_collision, &"NewsBoxes", [
		Vector4(-9.5, 1.02, -18.4, 0.486), Vector4(22.4, 1.02, -6.4, -2.656),
	], Vector3(0.53, 1.06, 0.48), map_scale)

	var shop := SHOPFRONT.instantiate() as Node3D
	shop.name = "BayMercantile"
	shop.position = Vector3(-17.96, 1.02, -17.05) * map_scale
	shop.rotation.y = 0.486
	shop.scale = Vector3.ONE * map_scale
	props.add_child(shop)
	var neon := Label3D.new()
	neon.name = "MercantileNeon"
	neon.text = "BAY MERCANTILE"
	neon.font_size = 46
	neon.pixel_size = 0.0035
	neon.outline_size = 0
	neon.modulate = Color(0.12, 0.85, 0.76)
	neon.position = Vector3(0, 3.37, 0.266)
	neon.shaded = false
	neon.hide()
	neon.add_to_group("harbor_night_signs")
	shop.add_child(neon)


static func _add_landscaping(parent: Node3D, target_span: float) -> void:
	var scrub: Array = []
	var rock: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 321109
	var edge := maxf(260.0, target_span * 0.5 + 6.0)
	for side in range(4):
		var rotation := Basis(Vector3.UP, side * PI * 0.5)
		for i in range(24):
			var along := rng.randf_range(-edge + 18.0, edge - 18.0)
			var border := rotation * Vector3(along, 0.01, edge - rng.randf_range(6.0, 13.0))
			var size := rng.randf_range(0.63, 1.36)
			scrub.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), border))
			if i % 2 == 0:
				rock.append(Transform3D(rotation.scaled(Vector3.ONE * size),
					rotation * Vector3(along, -0.44, edge + rng.randf_range(0.9, 4.1))))
	DETAIL.batch_scene(parent, &"CoastalScrub", COAST_SCRUB, scrub, 36.0, 0.0, 105.0)
	DETAIL.batch_scene(parent, &"Riprap", COAST_ROCK, rock, 42.0, 0.0, 150.0)


static func _add_furniture(parent: Node3D, collision_group: Node3D, asset_name: String,
		anchors: Array[Vector4], dimensions: Vector3, scale: float) -> void:
	var transforms: Array[Transform3D] = []
	var shape := BoxShape3D.new()
	shape.size = dimensions * scale
	for anchor: Vector4 in anchors:
		var position := Vector3(anchor.x, anchor.y, anchor.z) * scale
		var rotation := Basis(Vector3.UP, anchor.w)
		transforms.append(Transform3D(rotation.scaled(Vector3.ONE * scale), position))
		_add_collision(collision_group, shape, position + Vector3.UP * shape.size.y * 0.5, rotation)
	_batch_props(parent, asset_name, transforms)


static func _add_collision(group: Node3D, shape: Shape3D, position: Vector3,
		rotation: Basis = Basis.IDENTITY) -> void:
	var body := StaticBody3D.new()
	body.transform = Transform3D(rotation, position)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	group.add_child(body)


static func _batch_props(parent: Node3D, asset_name: StringName, transforms: Array[Transform3D]) -> void:
	DETAIL.batch_scene(parent, asset_name, PROP_MESHES[asset_name], transforms, 48.0)

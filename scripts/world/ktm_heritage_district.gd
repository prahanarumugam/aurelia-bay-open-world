extends Node3D

# Playable KTM Heritage District showcase scene integrating all imported landmarks,
# textures, and ambient soundscape from godot-4-ktm-free-world-main.zip.
# Press [F8] anytime to jump back to Aurelia Bay Boulevard (scenes/main/main.tscn).

const ModelFitScript := preload("res://scripts/systems/model_fit.gd")
const AMBIENT_MP3 := "res://assets/imported_ktm_world/audio/basantapur-square.mp3"
const SHINE_TEX := "res://assets/imported_ktm_world/textures/kal-bhairav-surface.jpg"

const LANDMARKS := [
	{"name": "BasantapurCore", "path": "res://assets/imported_ktm_world/models/basantapur_core.glb", "pos": Vector3(0.0, 0.0, 48.0), "size": 96.0, "range": 420.0, "height_mode": false},
	{"name": "DharaharaTower", "path": "res://assets/imported_ktm_world/models/nexperience/dharahara.glb", "pos": Vector3(-56.0, 0.0, 66.0), "size": 58.0, "range": 520.0, "height_mode": true},
	{"name": "GhantagharClock", "path": "res://assets/imported_ktm_world/models/nexperience/ghantaghar.glb", "pos": Vector3(54.0, 0.0, 62.0), "size": 30.0, "range": 450.0, "height_mode": true},
	{"name": "RaniPokhari", "path": "res://assets/imported_ktm_world/models/nexperience/rani.glb", "pos": Vector3(110.0, 0.0, 40.0), "size": 95.0, "range": 480.0, "height_mode": false},
	{"name": "RatnaPark", "path": "res://assets/imported_ktm_world/models/nexperience/ratna.glb", "pos": Vector3(-115.0, 0.0, 40.0), "size": 95.0, "range": 480.0, "height_mode": false},
	{"name": "TundikhelGrounds", "path": "res://assets/imported_ktm_world/models/nexperience/tundikhel.glb", "pos": Vector3(0.0, 0.0, 165.0), "size": 140.0, "range": 520.0, "height_mode": false},
	{"name": "HeritageBuilding", "path": "res://assets/imported_ktm_world/building.glb", "pos": Vector3(-36.0, 0.0, 12.0), "size": 18.0, "range": 260.0, "height_mode": true},
	{"name": "PatanLionWest", "path": "res://assets/imported_ktm_world/models/patan_lion.glb", "pos": Vector3(-6.0, 0.0, 8.0), "size": 2.8, "range": 180.0, "height_mode": true},
	{"name": "PatanLionEast", "path": "res://assets/imported_ktm_world/models/patan_lion.glb", "pos": Vector3(6.0, 0.0, 8.0), "size": 2.8, "range": 180.0, "height_mode": true},
]


func _ready() -> void:
	_build_paving_ground()
	_spawn_landmarks()
	_build_shrine_plaque()
	_start_ambient_audio()
	GameManager.show_toast("KTM HERITAGE DISTRICT • [F8] AURELIA BAY")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F8:
		GameManager.is_paused = false
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/main/main.tscn")


func _build_paving_ground() -> void:
	var sb := StaticBody3D.new()
	sb.name = "PlazaGround"
	sb.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(520.0, 1.0, 520.0)
	cs.shape = bs
	cs.position = Vector3(0.0, -0.5, 60.0)
	sb.add_child(cs)

	var pm := PlaneMesh.new()
	pm.size = Vector2(520.0, 520.0)
	var mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/textures/ktm_polyhaven/paving-diff.jpg"):
		mat.albedo_texture = load("res://assets/textures/ktm_polyhaven/paving-diff.jpg")
	if ResourceLoader.exists("res://assets/textures/ktm_polyhaven/paving-normal.jpg"):
		mat.normal_enabled = true
		mat.normal_texture = load("res://assets/textures/ktm_polyhaven/paving-normal.jpg")
	if ResourceLoader.exists("res://assets/textures/ktm_polyhaven/paving-rough.jpg"):
		mat.roughness_texture = load("res://assets/textures/ktm_polyhaven/paving-rough.jpg")
	mat.uv1_scale = Vector3(90.0, 90.0, 1.0)
	mat.roughness = 0.88
	pm.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.position = Vector3(0.0, 0.0, 60.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sb.add_child(mi)
	add_child(sb)


func _spawn_landmarks() -> void:
	for lm in LANDMARKS:
		var path: String = lm["path"]
		if not ResourceLoader.exists(path):
			push_warning("KTM landmark missing: " + path)
			continue
		var packed := load(path) as PackedScene
		if packed == null:
			continue
		var holder := Node3D.new()
		holder.name = lm["name"]
		holder.position = lm["pos"]
		var inst := packed.instantiate() as Node3D
		holder.add_child(inst)
		add_child(holder)
		if lm["height_mode"]:
			ModelFitScript.fit_by_height(inst, float(lm["size"]), 0.0)
		else:
			ModelFitScript.fit_by_max_dim(inst, float(lm["size"]), 0.0)
		if lm["name"] == "PatanLionEast":
			inst.scale.x *= -1.0
		_apply_cull_and_collision(inst, float(lm["range"]))


func _apply_cull_and_collision(node: Node, range_end: float) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.visibility_range_end = range_end
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		if mi.mesh != null and mi.mesh.get_surface_count() > 0:
			var shape := mi.mesh.create_trimesh_shape()
			if shape != null:
				shape.backface_collision = true
				var sb := StaticBody3D.new()
				sb.collision_layer = 1
				var cs := CollisionShape3D.new()
				cs.shape = shape
				sb.add_child(cs)
				mi.add_child(sb)
	for c in node.get_children():
		_apply_cull_and_collision(c, range_end)


func _build_shrine_plaque() -> void:
	if not ResourceLoader.exists(SHINE_TEX):
		return
	var sb := StaticBody3D.new()
	sb.name = "KalBhairavPlaque"
	sb.position = Vector3(14.0, 0.0, 12.0)
	var ped := BoxMesh.new()
	ped.size = Vector3(3.2, 4.0, 0.6)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.24, 0.18, 0.15)
	pmat.roughness = 0.85
	ped.material = pmat
	var pmi := MeshInstance3D.new()
	pmi.mesh = ped
	pmi.position.y = 2.0
	sb.add_child(pmi)

	var face := QuadMesh.new()
	face.size = Vector2(2.6, 3.2)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_texture = load(SHINE_TEX)
	fmat.roughness = 0.65
	fmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	face.material = fmat
	var fmi := MeshInstance3D.new()
	fmi.mesh = face
	fmi.position = Vector3(0.0, 2.1, -0.32)
	sb.add_child(fmi)

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(3.2, 4.0, 0.6)
	cs.shape = bs
	cs.position.y = 2.0
	sb.add_child(cs)
	add_child(sb)


func _start_ambient_audio() -> void:
	if not ResourceLoader.exists(AMBIENT_MP3):
		return
	var stream := load(AMBIENT_MP3) as AudioStream
	if stream == null:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = -14.0
	player.autoplay = true
	add_child(player)

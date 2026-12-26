extends Node3D

@export var block_scene: PackedScene
@export var asphalt_mat: Material
@export var barrier_mat: Material

const BLOCK_SPACING := 140.0
const WORLD_HALF := 210.0

func _ready() -> void:
	_build_expanded_ground_and_ocean()
	_build_guardrails()
	_build_outer_blocks()

func _build_expanded_ground_and_ocean() -> void:
	# Huge continuous asphalt floor covering all 3x3 blocks
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(440, 1.0, 440)
	col.shape = shape
	col.position = Vector3(0, -0.58, 0)
	body.add_child(col)

	var mesh := BoxMesh.new()
	mesh.size = Vector3(440, 0.16, 440)
	mesh.material = asphalt_mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = Vector3(0, -0.16, 0)
	body.add_child(mi)
	add_child(body)

	# Shimmering coastal ocean plane beyond the seawall
	var water_mesh := PlaneMesh.new()
	water_mesh.size = Vector2(1600, 1600)
	var water_mat := StandardMaterial3D.new()
	water_mat.albedo_color = Color(0.06, 0.30, 0.44, 1)
	water_mat.roughness = 0.14
	water_mat.metallic = 0.35
	water_mesh.material = water_mat
	var water_mi := MeshInstance3D.new()
	water_mi.mesh = water_mesh
	water_mi.position = Vector3(0, -1.8, 0)
	add_child(water_mi)

func _build_guardrails() -> void:
	var walls := [
		[Vector3(0, 0.7, -WORLD_HALF), Vector3(WORLD_HALF * 2.0 + 4, 1.6, 2.0)],
		[Vector3(0, 0.7,  WORLD_HALF), Vector3(WORLD_HALF * 2.0 + 4, 1.6, 2.0)],
		[Vector3(-WORLD_HALF, 0.7, 0), Vector3(2.0, 1.6, WORLD_HALF * 2.0 + 4)],
		[Vector3( WORLD_HALF, 0.7, 0), Vector3(2.0, 1.6, WORLD_HALF * 2.0 + 4)],
	]
	for w in walls:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.position = w[0]
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = w[1]
		col.shape = shape
		body.add_child(col)

		var mesh := BoxMesh.new()
		mesh.size = w[1]
		mesh.material = barrier_mat
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		body.add_child(mi)
		add_child(body)

func _build_outer_blocks() -> void:
	if block_scene == null:
		return
	var rot_steps := [0.0, PI * 0.5, PI, PI * 1.5]
	var i := 0
	for gx in range(-1, 2):
		for gz in range(-1, 2):
			if gx == 0 and gz == 0:
				continue
			var blk := block_scene.instantiate() as Node3D
			blk.position = Vector3(gx * BLOCK_SPACING, 0.0, gz * BLOCK_SPACING)
			blk.rotation.y = rot_steps[i % rot_steps.size()]
			add_child(blk)
			i += 1

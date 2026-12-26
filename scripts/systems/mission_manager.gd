extends Node3D

enum Stage { ENTER_CAR, STREET_RUN, MEET_CONTACT, STREET_CLEANUP, FREE_ROAM }

const CHECKPOINTS: Array[Vector3] = [
	Vector3(3, 21.15, -125),
	Vector3(-125, 21.15, -125),
	Vector3(-125, 21.15, 0),
	Vector3(-25, 21.15, 0),
]
const CONTACT_POS := Vector3(-22, 21.12, 11.8)

var checkpoints: Array[Vector3] = []
var contact_pos: Vector3 = CONTACT_POS

var stage: int = Stage.ENTER_CAR
var cp_index: int = 0
var beacon_root: Node3D = null
var beacon_ring: MeshInstance3D = null
var beacon_beam: MeshInstance3D = null
var pulse_time: float = 0.0
var car_ref: Node3D = null

func _ready() -> void:
	if checkpoints.is_empty():
		checkpoints.assign(CHECKPOINTS)
	car_ref = get_tree().get_first_node_in_group("vehicles") as Node3D
	_build_beacon()
	GameManager.set_mission("FIRST RIDE", "Enter the Apex GT Supercar [F]", "")

func _build_beacon() -> void:
	beacon_root = Node3D.new()
	add_child(beacon_root)

	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 2.92
	ring_mesh.outer_radius = 3.1
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.08, 0.88, 1.0, 0.92)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(0.08, 0.88, 1.0)
	ring_mat.emission_energy_multiplier = 2.6
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mesh.material = ring_mat
	beacon_ring = MeshInstance3D.new()
	beacon_ring.mesh = ring_mesh
	beacon_ring.position = Vector3(0, 0.22, 0)
	beacon_root.add_child(beacon_ring)

	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = 0.55
	beam_mesh.bottom_radius = 1.65
	beam_mesh.height = 18.0
	var beam_mat := StandardMaterial3D.new()
	beam_mat.albedo_color = Color(0.96, 0.78, 0.12, 0.18)
	beam_mat.emission_enabled = true
	beam_mat.emission = Color(0.96, 0.78, 0.12)
	beam_mat.emission_energy_multiplier = 1.6
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mesh.material = beam_mat
	beacon_beam = MeshInstance3D.new()
	beacon_beam.mesh = beam_mesh
	beacon_beam.position = Vector3(0, 9.0, 0)
	beacon_root.add_child(beacon_beam)

func _set_beacon_color(c: Color) -> void:
	var rm := beacon_ring.mesh.material as StandardMaterial3D
	rm.albedo_color = Color(c.r, c.g, c.b, 0.92)
	rm.emission = c
	var bm := beacon_beam.mesh.material as StandardMaterial3D
	bm.albedo_color = Color(c.r, c.g, c.b, 0.18)
	bm.emission = c

func _get_actor_pos() -> Vector3:
	if GameManager.active_vehicle != null:
		return GameManager.active_vehicle.global_position
	if GameManager.player != null:
		return GameManager.player.global_position
	return Vector3.ZERO

func _get_living_targets() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for t in get_tree().get_nodes_in_group("quest_targets"):
		if t is Node3D and t.get("is_dead") != true:
			out.append(t as Node3D)
	return out

func _process(delta: float) -> void:
	pulse_time += delta
	var actor_pos := _get_actor_pos()

	if beacon_root.visible:
		beacon_ring.rotation.y += delta * 1.4
		var sc := 1.0 + sin(pulse_time * 3.8) * 0.08
		beacon_ring.scale = Vector3(sc, 1.0, sc)

	match stage:
		Stage.ENTER_CAR:
			if car_ref == null:
				car_ref = get_tree().get_first_node_in_group("vehicles") as Node3D
			if car_ref != null:
				beacon_root.visible = actor_pos.distance_to(car_ref.global_position) > 6.0
				beacon_root.global_position = car_ref.global_position
				GameManager.active_objective_pos = car_ref.global_position
				GameManager.has_active_objective = true
				var d := int(actor_pos.distance_to(car_ref.global_position))
				GameManager.set_mission("FIRST RIDE", "Drive a car [F]  •  2/3: Guns", "%dm" % d)
			if GameManager.active_vehicle != null:
				stage = Stage.STREET_RUN
				cp_index = 0
				GameManager.add_cash(1000)
				GameManager.show_toast("+$1,000  •  APEX STREET RUN STARTED!")

		Stage.STREET_RUN:
			var target := checkpoints[cp_index]
			beacon_root.visible = true
			beacon_root.global_position = target
			GameManager.active_objective_pos = target
			GameManager.has_active_objective = true
			var dist := actor_pos.distance_to(target)
			GameManager.set_mission(
				"APEX STREET RUN",
				"Checkpoint %d / %d (Shift = Nitro)" % [cp_index + 1, checkpoints.size()],
				"%dm" % int(dist)
			)
			if dist < 9.0 and GameManager.active_vehicle != null:
				cp_index += 1
				if cp_index >= checkpoints.size():
					stage = Stage.MEET_CONTACT
					GameManager.add_cash(5000)
					GameManager.show_toast("+$5,000  •  STREET RUN COMPLETE!")
				else:
					GameManager.add_cash(500)
					GameManager.show_toast("CHECKPOINT %d / %d  +$500" % [cp_index, checkpoints.size()])

		Stage.MEET_CONTACT:
			beacon_root.visible = true
			beacon_root.global_position = contact_pos
			GameManager.active_objective_pos = contact_pos
			GameManager.has_active_objective = true
			var dist := actor_pos.distance_to(contact_pos)
			GameManager.set_mission("DOWNTOWN CONTACT", "Meet Contact on the sidewalk [E]", "%dm" % int(dist))
			if dist < 4.5 and GameManager.active_vehicle == null:
				GameManager.set_interaction_prompt("[E]  TAKE HIT CONTRACT")
				if Input.is_action_just_pressed("interact"):
					GameManager.set_interaction_prompt("")
					GameManager.add_cash(2000)
					stage = Stage.STREET_CLEANUP
					_set_beacon_color(Color(1.0, 0.18, 0.22))
					GameManager.show_toast("CONTRACT ACCEPTED  •  ELIMINATE 3 TARGETS!")

		Stage.STREET_CLEANUP:
			var alive := _get_living_targets()
			if alive.is_empty():
				stage = Stage.FREE_ROAM
				beacon_root.visible = false
				GameManager.has_active_objective = false
				GameManager.add_cash(7500)
				GameManager.show_toast("CONTRACT COMPLETE  +$7,500!")
				GameManager.set_mission("FREE ROAM", "Explore Port Meridian • [2] Pistol [3] Rifle", "")
			else:
				var nearest := alive[0]
				var best_d := actor_pos.distance_to(nearest.global_position)
				for a in alive:
					var dd := actor_pos.distance_to(a.global_position)
					if dd < best_d:
						best_d = dd
						nearest = a
				beacon_root.visible = true
				beacon_root.global_position = nearest.global_position
				GameManager.active_objective_pos = nearest.global_position
				GameManager.has_active_objective = true
				GameManager.set_mission(
					"STREET CLEANUP",
					"Eliminate Targets (%d left) [LMB]" % alive.size(),
					"%dm" % int(best_d)
				)

		Stage.FREE_ROAM:
			beacon_root.visible = false
			GameManager.has_active_objective = false

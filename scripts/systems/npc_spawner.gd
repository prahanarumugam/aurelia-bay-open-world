extends Node3D

const ModelFitScript := preload("res://scripts/systems/model_fit.gd")

@export var pedestrian_scene: PackedScene

const CIVILIANS := [
	preload("res://assets/characters/aurelia/bay_resident.glb"),
	preload("res://assets/characters/aurelia/bay_worker.glb"),
]
const CONTACT := preload("res://assets/characters/aurelia/harbor_contact.glb")
const SECURITY := preload("res://assets/characters/aurelia/private_security.glb")

func _ready() -> void:
	if pedestrian_scene == null:
		return
	var routes: Array = []
	for x in [-125, 0, 125]:
		for side in [-1, 1]:
			var edge: float = x + side * 11.9
			routes.append([Vector3(edge,21.1,18), Vector3(edge,21.1,105),
				Vector3(edge,21.1,82), Vector3(edge,21.1,14)])

	for route in routes:
		for copy in range(2):
			var npc := pedestrian_scene.instantiate() as CharacterBody3D
			var wps: Array[Vector3] = []
			for p in route:
				wps.append(p)
			npc.set("waypoints", wps)
			npc.set("current_wp", (copy * 2) % wps.size())
			npc.set("walk_speed", randf_range(1.4, 2.05))
			npc.position = wps[(copy * 2) % wps.size()] + Vector3(randf_range(-0.4, 0.4), 0.0, randf_range(-0.4, 0.4))
			_mount_visual(npc, CIVILIANS[copy], 1.68 if copy == 0 else 1.80)
			add_child(npc)

	# Mission Contact NPC (VIP Suit) waiting in Downtown Park Plaza
	var contact := pedestrian_scene.instantiate() as CharacterBody3D
	contact.name = "MissionContact"
	contact.set("is_static_contact", true)
	contact.position = preload("res://scripts/systems/mission_manager.gd").CONTACT_POS
	_mount_visual(contact, CONTACT, 1.82)
	add_child(contact)

	# 3 Hostile Bodyguard Targets (Guard Suit) for STREET CLEANUP Quest
	var target_positions: Array[Vector3] = [
		Vector3(-11.8,21.1,-31), Vector3(-57,21.1,-11.8), Vector3(11.8,21.1,-53)
	]
	for t in range(target_positions.size()):
		var enemy := pedestrian_scene.instantiate() as CharacterBody3D
		enemy.name = "HostileTarget_%d" % t
		enemy.set("is_static_contact", true)
		enemy.set("is_hostile_target", true)
		enemy.set("max_hp", 80.0)
		enemy.add_to_group("quest_targets")
		enemy.position = target_positions[t]
		_mount_visual(enemy, SECURITY, 1.80)
		add_child(enemy)

func _mount_visual(npc: CharacterBody3D, scene: PackedScene, target_h: float) -> void:
	var vr := npc.get_node_or_null("VisualRoot") as Node3D
	if vr == null:
		return
	var inst := scene.instantiate() as Node3D
	vr.add_child(inst)
	ModelFitScript.fit_by_height(inst, target_h, 0.0)
	for mesh: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		mesh.lod_bias = 0.36
		mesh.visibility_range_end = 105.0
		mesh.visibility_range_end_margin = 7.0


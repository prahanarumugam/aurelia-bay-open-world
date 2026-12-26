extends Node3D
## Story: a new arrival runs jobs for dispatcher Mara Quill to clear a debt.
## Side activity: 20 lost kestrel feathers.

var world: Node3D
var index := 0
var step := 0
var timer := 0.0
var found: Array[int] = []
var hostiles: Array[Node] = []
var beacon: MeshInstance3D
var feathers: Array[Node3D] = []

var steps: Array = []

func _ready() -> void:
	var race_points: Array = []
	var road: Array = world.data.roads.highway.points
	for i in 8:
		race_points.append(world.v3(road[(i + 1) * road.size() / 8 % road.size()]))
	steps = [
		{"title": "FIRST WHEELS", "text": "Get into any car [F]", "type": "drive", "pay": 100},
		{"title": "DOCKSIDE PARCEL", "text": "Collect Mara's parcel at the docks", "type": "reach", "at": world.place("docks"), "pay": 400},
		{"title": "LAKE RUN", "text": "Deliver to the lake village before time runs out", "type": "reach", "at": world.place("village"), "time": 210.0, "pay": 700},
		{"title": "LOOP RACE", "text": "Hit every checkpoint around the highway", "type": "race", "points": race_points, "time": 330.0, "pay": 1500},
		{"title": "KESTREL SUMMIT", "text": "Climb to the radio post on Mount Kestrel", "type": "reach", "at": world.place("summit"), "pay": 800},
		{"title": "DROP ZONE", "text": "Jump, open the parachute [SPACE], land on the city pad", "type": "skydive", "at": world.place("village") + Vector3(0, 0, 0), "pay": 1200},
		{"title": "DOCK TROUBLE", "text": "Deal with the three smugglers at the docks", "type": "eliminate", "pay": 2000},
		{"title": "HOT PROPERTY", "text": "The police are on to you. Lose them", "type": "escape", "pay": 2500},
		{"title": "LAST FLIGHT", "text": "Meet Mara at the airfield", "type": "reach", "at": world.place("airfield"), "pay": 5000},
	]
	steps[5].at = world.place("skydive")
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 0.75, 0.15, 0.35)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var column := CylinderMesh.new()
	column.top_radius = 3.0
	column.bottom_radius = 3.0
	column.height = 120.0
	column.material = mat
	beacon = MeshInstance3D.new()
	beacon.mesh = column
	add_child(beacon)
	_scatter_feathers()

func _scatter_feathers() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.95, 0.9)
	mat.emission_enabled = true
	mat.emission = mat.albedo_color
	mat.emission_energy_multiplier = 2.0
	var shard := PrismMesh.new()
	shard.size = Vector3(0.6, 1.4, 0.15)
	shard.material = mat
	for i in 20:
		var node := MeshInstance3D.new()
		node.mesh = shard
		var road: Array = world.data.roads.values()[i % 3].points
		var at: Vector3 = world.v3(road[rng.randi() % road.size()])
		node.position = at + Vector3(rng.randf_range(-20, 20), 0, rng.randf_range(-20, 20))
		node.set_meta("id", i)
		node.set_meta("placed", false)
		add_child(node)
		feathers.append(node)

func begin() -> void:
	step = 0
	for hostile in hostiles:
		hostile.queue_free()
	hostiles.clear()
	if index >= steps.size():
		GameManager.set_mission("FREE ROAM", "Story complete. Feathers %d/20" % found.size())
		GameManager.has_active_objective = false
		beacon.visible = false
		return
	var job: Dictionary = steps[index]
	timer = job.get("time", 0.0)
	GameManager.set_mission(job.title, job.text)
	if job.type == "eliminate":
		var base: Vector3 = world.place("docks")
		for offset in [Vector3(-40, 1, -30), Vector3(20, 1, 40), Vector3(90, 1, 20)]:
			var route: Array[Vector3] = []
			hostiles.append(world.spawn_person(base + offset, route, true))
	elif job.type == "escape":
		world.add_stars(3)

func objective() -> Variant:
	if index >= steps.size():
		return null
	var job: Dictionary = steps[index]
	match job.type:
		"reach", "skydive":
			return job.at
		"race":
			return job.points[step]
		"eliminate":
			for hostile in hostiles:
				if not hostile.is_dead:
					return hostile.global_position
	return null

func kills_are_sanctioned() -> bool:
	return index < steps.size() and steps[index].type == "eliminate"

func complete() -> void:
	var job: Dictionary = steps[index]
	GameManager.add_cash(job.pay)
	GameManager.show_toast("%s COMPLETE  +$%d" % [job.title, job.pay])
	world.last_kills = GameManager.kills
	index += 1
	world.save_game()
	begin()

func fail(reason: String) -> void:
	GameManager.show_toast("MISSION FAILED: " + reason)
	begin()

func on_wanted(stars: int) -> void:
	if index < steps.size() and steps[index].type == "escape" and stars == 0:
		complete()

func on_parachute_landing(at: Vector3) -> void:
	if index >= steps.size() or steps[index].type != "skydive":
		return
	var pad: Vector3 = steps[index].at
	if Vector2(at.x - pad.x, at.z - pad.z).length() < 30.0:
		complete()
	else:
		GameManager.show_toast("Missed the pad. Press K to try again")

func _physics_process(delta: float) -> void:
	_update_feathers(delta)
	if index >= steps.size():
		return
	var job: Dictionary = steps[index]
	var here: Vector3 = world.actor().global_position
	var goal: Variant = objective()
	GameManager.has_active_objective = goal != null
	beacon.visible = goal != null
	if goal != null:
		GameManager.active_objective_pos = goal
		beacon.position = goal + Vector3.UP * 60.0
		var label := "%d m" % int(here.distance_to(goal))
		if timer > 0.0:
			label += "  %ds" % ceili(timer)
		GameManager.set_mission(job.title, job.text, label)
	if timer > 0.0:
		timer -= delta
		if timer <= 0.0:
			fail("out of time")
			return
	match job.type:
		"drive":
			if GameManager.active_vehicle != null:
				complete()
		"reach":
			if Vector2(here.x - goal.x, here.z - goal.z).length() < 18.0:
				complete()
		"race":
			if Vector2(here.x - goal.x, here.z - goal.z).length() < 22.0:
				step += 1
				if step >= job.points.size():
					complete()
				else:
					GameManager.show_toast("CHECKPOINT %d/%d" % [step, job.points.size()])
		"eliminate":
			if goal == null:
				complete()

func _update_feathers(delta: float) -> void:
	var here: Vector3 = world.actor().global_position
	for node in feathers:
		var id: int = node.get_meta("id")
		node.visible = not id in found
		if not node.visible:
			continue
		if not node.get_meta("placed") and Engine.get_physics_frames() > 2:
			node.position.y = world.ground_height(node.position) + 1.4
			node.set_meta("placed", true)
		node.rotate_y(delta * 2.0)
		if node.global_position.distance_to(here) < 3.5:
			found.append(id)
			GameManager.add_cash(200)
			GameManager.show_toast("FEATHER %d/20  +$200" % found.size())
			world.save_game()

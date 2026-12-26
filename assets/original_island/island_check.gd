extends SceneTree
## Headless check: drop the player at several points, confirm landing and walking.

func _initialize() -> void:
	var scene: Node = load("res://assets/original_island/kestrel_reach_test.tscn").instantiate()
	root.add_child(scene)
	_run(scene)

func _run(scene: Node) -> void:
	var p: CharacterBody3D = scene.get_node("Player")
	await physics_frame
	var spots := {"city": Vector3(-250, 20, 1150), "skydive": Vector3(-250, 700, 1150),
		"summit": Vector3(-700, 420, -1100), "desert": Vector3(1150, 150, -350),
		"west_hills": Vector3(-1100, 250, 100), "lake_floor": Vector3(750, 40, -520)}
	for spot: String in spots:
		p.global_position = spots[spot]
		p.velocity = Vector3.ZERO
		var frames := 0
		while frames < 1800 and not (frames > 5 and p.is_on_floor()):
			await physics_frame
			frames += 1
		var landed := p.is_on_floor()
		var start := p.global_position
		Input.action_press("move_forward")
		for i in 60:
			await physics_frame
		Input.action_release("move_forward")
		var moved := Vector2(p.global_position.x - start.x, p.global_position.z - start.z).length()
		print("CHECK %s landed=%s at=%s walked=%.2f m" % [spot, landed, start, moved])
	quit()

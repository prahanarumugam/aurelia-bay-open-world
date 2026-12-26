extends SceneTree
## Renders review views. Usage: -s this.gd -- <output folder>

func _initialize() -> void:
	var scene: Node = load("res://assets/original_island/kestrel_reach_test.tscn").instantiate()
	root.add_child(scene)
	_run()

func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var cam := Camera3D.new()
	cam.far = 30000.0
	root.add_child(cam)
	var views := {"aerial": [Vector3(0, 2400, 3300), Vector3(0, 0, 0)],
		"city": [Vector3(250, 220, 1850), Vector3(-250, 20, 1100)],
		"street": [Vector3(-250, 9, 1150), Vector3(-380, 30, 1150)],
		"lake": [Vector3(300, 130, -150), Vector3(800, 20, -560)],
		"mountain": [Vector3(100, 180, -300), Vector3(-700, 200, -1100)]}
	for view: String in views:
		cam.current = true
		cam.look_at_from_position(views[view][0], views[view][1])
		for i in 20:
			await process_frame
		root.get_texture().get_image().save_png(out.path_join(view + ".png"))
	quit()

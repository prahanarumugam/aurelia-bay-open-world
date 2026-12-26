extends SceneTree
## Renders in-game views. Usage: -s this.gd -- <output folder> --fresh

func _initialize() -> void:
	var world: Node3D = load("res://assets/original_island/game/kestrel_game.tscn").instantiate()
	root.add_child(world)
	_run(world)

func shot(name: String) -> void:
	for i in 40:
		await process_frame
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join(name + ".png"))

func _run(world: Node3D) -> void:
	for i in 90:
		await physics_frame
	await shot("play_start")
	var map: Control = world.find_child("FullMap", true, false)
	map.visible = true
	await shot("play_map")
	map.visible = false
	var car: Node3D = world.get_node("Coupe")
	car.enter_vehicle(world.player)
	for i in 90:
		await physics_frame
	await shot("play_car")
	car.exit_vehicle()
	world.air_drop(world.place("spawn"), 260.0)
	for i in 120:
		await physics_frame
	world.open_parachute()
	await shot("play_chute")
	var view := Camera3D.new()
	view.far = 20000.0
	root.add_child(view)
	view.current = true
	var docks: Vector3 = world.place("docks")
	view.look_at_from_position(docks + Vector3(200, 110, 280), docks)
	await shot("play_docks")
	var field: Vector3 = world.place("airfield")
	view.look_at_from_position(field + Vector3(-250, 130, 260), field)
	await shot("play_airfield")
	var home: Vector3 = world.place("spawn")
	view.look_at_from_position(home + Vector3(-22, 4.5, 4), home + Vector3(30, 3.0, -2))
	await shot("v2_boulevard")
	view.look_at_from_position(Vector3(-200, 190, 2350), Vector3(-200, 30, 1400))
	await shot("v2_skyline")
	view.look_at_from_position(Vector3(100, 16, 2000), Vector3(-200, 12, 1900))
	await shot("v2_beach")
	view.look_at_from_position(Vector3(-900, 40, 260), Vector3(-500, 30, -200))
	await shot("v2_hills")
	view.look_at_from_position(Vector3(0, 3400, 4300), Vector3(0, 0, 200))
	await shot("v2_island")
	quit()

extends SceneTree
## Headless playthrough: drives a car, opens the parachute, finishes every mission.

var failures := 0
var world: Node3D

func _initialize() -> void:
	world = load("res://assets/original_island/game/kestrel_game.tscn").instantiate()
	root.add_child(world)
	_run()

func check(label: String, ok: bool) -> void:
	print("CHECK %s %s" % ["PASS" if ok else "FAIL", label])
	if not ok:
		failures += 1

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func go(at: Vector3) -> void:
	var car: Node3D = root.get_node("GameManager").active_vehicle
	if car != null:
		car._recover_car(at + Vector3.UP * 1.2, 0.0)
	else:
		world.player.global_position = at + Vector3.UP * 1.0
		world.player.velocity = Vector3.ZERO
	await frames(20)

func _run() -> void:
	var gm: Node = root.get_node("GameManager")
	await frames(90)
	var missions: Node = world.missions
	missions.index = 0
	missions.found.clear()
	missions.begin()
	check("starts on first mission", missions.index == 0)

	var car: VehicleBody3D = world.get_node("Coupe")
	car.enter_vehicle(world.player)
	await frames(10)
	check("first wheels", missions.index == 1)
	var start := car.global_position
	Input.action_press("move_forward")
	await frames(150)
	Input.action_release("move_forward")
	check("car drives (%.1f m)" % start.distance_to(car.global_position), start.distance_to(car.global_position) > 8.0)

	await go(world.place("docks"))
	check("dockside parcel", missions.index == 2)
	await go(world.place("village"))
	check("lake run", missions.index == 3)
	for i in 8:
		await go(missions.objective())
	check("loop race", missions.index == 4)
	await go(world.place("summit"))
	check("summit", missions.index == 5)

	gm.active_vehicle.linear_velocity = Vector3.ZERO
	await frames(60)
	gm.active_vehicle.exit_vehicle()
	if gm.active_vehicle != null:
		await go(world.place("city"))
		await frames(60)
		gm.active_vehicle.exit_vehicle()
	check("left the car", gm.active_vehicle == null)
	await frames(10)
	var pad: Vector3 = missions.steps[5].at
	world.air_drop(pad, 300.0)
	await frames(150)
	world.open_parachute()
	await frames(60)
	check("parachute slows fall (%.1f)" % world.player.velocity.y, world.player.velocity.y > -7.0)
	var waited := 0
	while missions.index == 5 and waited < 4000:
		await physics_frame
		waited += 1
	check("drop zone", missions.index == 6)
	check("survived landing", gm.player_health > 90.0)

	await frames(10)
	for hostile in missions.hostiles:
		hostile.take_damage(500.0)
	await frames(10)
	check("dock trouble", missions.index == 7)
	await frames(30)
	check("police spawned", world.stars == 3 and world.police.size() == 3)
	for cruiser in world.police:
		cruiser.global_position = world.player.global_position + Vector3(900, 0, 0)
		cruiser.set_physics_process(false)
	await frames(540)
	check("escaped police", missions.index == 8 and world.stars == 0)
	await go(world.place("airfield"))
	check("last flight", missions.index == 9)

	world.air_drop(Vector3(world.data.lake.x, 0, world.data.lake.z), 60.0)
	world.open_parachute()
	await frames(900)
	check("swims in lake (y=%.1f)" % world.player.global_position.y, world.swimming and world.player.global_position.y > 19.0)
	gm.set_health(40.0)
	await go(world.get_node("Safehouse").global_position)
	await frames(30)
	check("safehouse heals", gm.player_health > 99.0)

	var plane: CharacterBody3D = world.get_node("Plane")
	await go(plane.global_position + Vector3(3, 0, 0))
	plane.enter_vehicle(world.player)
	Input.action_press("move_forward")
	await frames(200)
	Input.action_press("jump")
	await frames(240)
	Input.action_release("jump")
	Input.action_release("move_forward")
	check("plane takes off (y=%.0f)" % plane.global_position.y, plane.global_position.y > 40.0)
	plane.exit_vehicle()
	await frames(100)
	world.open_parachute()
	check("bail out of plane", gm.active_vehicle == null and world.player.visible)

	var boat: CharacterBody3D = world.get_node("Boat")
	boat.enter_vehicle(world.player)
	var from := boat.global_position
	Input.action_press("move_forward")
	await frames(180)
	Input.action_release("move_forward")
	check("boat sails (%.0f m)" % from.distance_to(boat.global_position), from.distance_to(boat.global_position) > 20.0)
	boat.exit_vehicle()
	check("traffic running", world.traffic_cars.size() == 14 and world.traffic_cars[0].speed > 5.0)
	check("pedestrians", get_nodes_in_group("pedestrians").size() >= 36)
	print("CHECK DONE failures=%d" % failures)
	quit(1 if failures else 0)

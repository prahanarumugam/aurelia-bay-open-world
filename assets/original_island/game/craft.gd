extends CharacterBody3D
## Player-flown plane or player-driven boat. Same enter/exit contract as the cars.

var world: Node3D
var kind := "plane"
var speed := 0.0
var is_driven := false
var driver: CharacterBody3D
var car_cam: Camera3D

func _ready() -> void:
	add_to_group("craft")
	collision_layer = 4
	collision_mask = 1
	var plane := kind == "plane"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 1.6, 7.0) if plane else Vector3(2.6, 1.0, 6.0)
	shape.shape = box
	shape.position.y = box.size.y * 0.5
	add_child(shape)
	var white := Color(0.92, 0.93, 0.95)
	var red := Color(0.8, 0.18, 0.12)
	if plane:
		_part(Vector3(1.4, 1.3, 7.0), Vector3(0, 1.4, 0), white)
		_part(Vector3(11.0, 0.16, 1.7), Vector3(0, 1.8, 0.6), red)
		_part(Vector3(4.2, 0.12, 1.0), Vector3(0, 1.7, -3.1), red)
		_part(Vector3(0.14, 1.5, 1.1), Vector3(0, 2.5, -3.1), red)
		_part(Vector3(2.4, 0.16, 0.12), Vector3(0, 1.4, 3.6), Color(0.1, 0.1, 0.1))
		for x in [-0.9, 0.9]:
			_part(Vector3(0.25, 0.8, 0.8), Vector3(x, 0.4, 0.8), Color(0.12, 0.12, 0.13))
	else:
		_part(Vector3(2.6, 0.9, 5.0), Vector3(0, 0.5, -0.4), white)
		_part(Vector3(1.8, 0.8, 1.4), Vector3(0, 0.5, 2.6), white)
		_part(Vector3(2.7, 0.2, 5.1), Vector3(0, 0.75, -0.4), red)
		_part(Vector3(1.9, 0.6, 0.2), Vector3(0, 1.25, 0.5), Color(0.25, 0.4, 0.55))
	car_cam = Camera3D.new()
	car_cam.far = 20000.0
	car_cam.fov = 70.0
	add_child(car_cam)
	car_cam.position = Vector3(0, 4.8, -13.0)
	car_cam.rotation = Vector3(-0.2, PI, 0)

func _part(size: Vector3, at: Vector3, colour: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.roughness = 0.5
	mesh.material = mat
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	add_child(node)

func _unhandled_input(event: InputEvent) -> void:
	if GameManager.is_paused or not event.is_action_pressed("enter_vehicle"):
		return
	if is_driven:
		exit_vehicle()
		get_viewport().set_input_as_handled()
	elif GameManager.active_vehicle == null and global_position.distance_to(world.player.global_position) < 7.0:
		enter_vehicle(world.player)
		get_viewport().set_input_as_handled()

func enter_vehicle(player: CharacterBody3D) -> void:
	driver = player
	is_driven = true
	GameManager.active_vehicle = self
	GameManager.emit_weapon_state("", 0, 0, false)
	player.visible = false
	player.process_mode = Node.PROCESS_MODE_DISABLED
	car_cam.current = true

func exit_vehicle() -> void:
	if not is_driven:
		return
	is_driven = false
	GameManager.active_vehicle = null
	GameManager.emit_vehicle_state(false, 0.0, "N", 0.0)
	# beside the craft; bailing out of a flying plane leaves the parachute to the player
	driver.global_position = global_position + global_transform.basis.x * 3.5 + Vector3.UP * 0.5
	driver.velocity = Vector3.ZERO
	driver.visible = true
	driver.process_mode = Node.PROCESS_MODE_INHERIT
	driver.cam_node.current = true
	car_cam.current = false
	driver.weapon_mount.call("_emit_ui")

func _physics_process(delta: float) -> void:
	var throttle := Input.get_axis("move_backward", "move_forward") if is_driven else 0.0
	var turn := Input.get_axis("move_right", "move_left") if is_driven else 0.0
	if kind == "plane":
		_fly(delta, throttle, turn)
	else:
		_sail(delta, throttle, turn)
	if is_driven:
		GameManager.emit_vehicle_state(true, absf(speed) * 3.6, "A" if kind == "plane" else "B", 100.0)

func _fly(delta: float, throttle: float, turn: float) -> void:
	speed = clampf(speed + (throttle * 14.0 - (1.0 if is_driven else 8.0)) * delta, 0.0, 75.0)
	rotation.y += turn * delta * (0.9 if speed > 4.0 else 0.0)
	rotation.z = lerpf(rotation.z, -turn * 0.5 if not is_on_floor() else 0.0, 3.0 * delta)
	var climb := 0.0
	if is_driven and speed > 28.0:
		if Input.is_action_pressed("jump"):
			climb = 16.0
		elif Input.is_action_pressed("sprint"):
			climb = -18.0
	elif not is_on_floor():
		climb = -12.0 if is_driven else -30.0
	var forward := Vector3(sin(rotation.y), 0, cos(rotation.y))
	velocity = forward * speed + Vector3.UP * (climb if climb != 0.0 else (-2.0 if is_on_floor() else 0.0))
	rotation.x = lerpf(rotation.x, -atan2(climb, maxf(speed, 20.0)), 3.0 * delta)
	var impact := speed
	move_and_slide()
	if impact > 30.0 and is_on_wall():
		speed = 0.0
		if is_driven:
			world.damage(45.0)
			GameManager.show_toast("CRASHED")
	if global_position.y < 0.0:
		var was_driven := is_driven
		exit_vehicle()
		reset_to_home()
		if was_driven:
			GameManager.show_toast("DITCHED - plane returned to the airfield")

func _sail(delta: float, throttle: float, turn: float) -> void:
	speed = move_toward(speed, throttle * (24.0 if throttle > 0.0 else 8.0), 9.0 * delta)
	rotation.y += turn * delta * clampf(speed / 8.0, -1.0, 1.0)
	var forward := Vector3(sin(rotation.y), 0, cos(rotation.y))
	var next := global_position + forward * speed * delta
	if world.ground_height(next + forward * 3.0 * signf(speed)) < -0.6:
		global_position = Vector3(next.x, 0.0, next.z)
	else:
		speed = 0.0

func reset_to_home() -> void:
	speed = 0.0
	velocity = Vector3.ZERO
	global_transform = get_meta("home")

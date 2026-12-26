extends VehicleBody3D

const HARBOR_LIGHTS := preload("res://scripts/vehicles/harbor_vehicle_lights.gd")
const ENGINE_SFX_PATH := "res://assets/audio/ktm/engine_loop.wav"

@export var max_engine_force: float = 2050.0
@export var boost_force_multiplier: float = 1.65
@export var max_brake_force: float = 95.0
@export var max_steer_angle: float = 0.48
@export var enter_distance: float = 4.4

@onready var cam_pivot: Node3D = $CameraPivot
@onready var cam_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var car_cam: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var exit_point: Marker3D = $ExitPoint
@onready var wheel_rl: VehicleWheel3D = $Wheel_RL
@onready var wheel_rr: VehicleWheel3D = $Wheel_RR

var is_driven: bool = false
var nitro: float = 100.0
var cam_yaw: float = 0.0
var cam_pitch: float = 0.18
var prompt_shown: bool = false
var driver_ref: CharacterBody3D = null
var last_safe_pos: Vector3 = Vector3(4.2, 0.8, 14.0)
var last_safe_yaw: float = 0.0
var engine_audio: AudioStreamPlayer3D = null

func _ready() -> void:
	var lighting := HARBOR_LIGHTS.new()
	lighting.name = "VehicleLighting"
	add_child(lighting)
	if ResourceLoader.exists(ENGINE_SFX_PATH):
		var sfx := load(ENGINE_SFX_PATH) as AudioStream
		if sfx is AudioStreamWAV:
			var wav := (sfx as AudioStreamWAV).duplicate() as AudioStreamWAV
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			if wav.loop_end <= 0 and wav.mix_rate > 0:
				wav.loop_end = int(wav.get_length() * wav.mix_rate)
			sfx = wav
		engine_audio = AudioStreamPlayer3D.new()
		engine_audio.stream = sfx
		engine_audio.unit_size = 12.0
		engine_audio.volume_db = -10.0
		engine_audio.max_distance = 75.0
		add_child(engine_audio)
	add_to_group("vehicles")
	cam_arm.add_excluded_object(get_rid())
	car_cam.current = false
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, -0.22, 0.05)
	continuous_cd = true
	last_safe_pos = global_position
	last_safe_yaw = global_rotation.y

func _unhandled_input(event: InputEvent) -> void:
	if GameManager.is_paused:
		return
	if is_driven and event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens := SettingsManager.mouse_sensitivity
		cam_yaw -= event.relative.x * sens
		cam_pitch = clampf(cam_pitch + event.relative.y * sens, deg_to_rad(-30.0), deg_to_rad(25.0))
	elif is_driven and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_X:
		if global_transform.basis.y.dot(Vector3.UP) < 0.65:
			_recover_car(last_safe_pos + Vector3.UP, last_safe_yaw)
		elif wheel_rl.is_in_contact() and wheel_rr.is_in_contact():
			_recover_car(global_position + Vector3.UP * 0.6, global_rotation.y)
	elif event.is_action_pressed("enter_vehicle"):
		if is_driven:
			exit_vehicle()
			get_viewport().set_input_as_handled()
		elif GameManager.player != null and GameManager.active_vehicle == null:
			var dist := global_position.distance_to(GameManager.player.global_position)
			if dist <= enter_distance:
				enter_vehicle(GameManager.player as CharacterBody3D)
				get_viewport().set_input_as_handled()

func _recover_car(pos: Vector3, yaw: float) -> void:
	global_position = pos
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_rotation = Vector3(0.0, yaw, 0.0)
	PhysicsServer3D.body_set_state(get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM,global_transform)
	sleeping = false

func enter_vehicle(player: CharacterBody3D) -> void:
	driver_ref = player
	is_driven = true
	GameManager.active_vehicle = self
	GameManager.set_interaction_prompt("")
	GameManager.emit_weapon_state("", 0, 0, false)
	prompt_shown = false

	player.visible = false
	player.set_physics_process(false)
	player.process_mode = Node.PROCESS_MODE_DISABLED

	var p_cam := player.get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
	if p_cam != null:
		p_cam.current = false
	cam_yaw = 0.0
	car_cam.current = true
	if engine_audio != null and not engine_audio.playing:
		engine_audio.pitch_scale = 0.82
		engine_audio.play()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func exit_vehicle() -> void:
	if not is_driven or driver_ref == null:
		return
	var exit_position: Variant = _find_clear_exit()
	if exit_position == null:
		GameManager.show_toast("No room to exit")
		return
	is_driven = false
	engine_force = 0.0
	brake = 40.0
	steering = 0.0
	if engine_audio != null and engine_audio.playing:
		engine_audio.stop()
	GameManager.active_vehicle = null
	GameManager.emit_vehicle_state(false, 0.0, "N", nitro)

	driver_ref.global_position = exit_position
	driver_ref.velocity = Vector3.ZERO
	driver_ref.visible = true
	driver_ref.process_mode = Node.PROCESS_MODE_INHERIT
	driver_ref.set_physics_process(true)
	var p_cam := driver_ref.get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
	if p_cam != null:
		p_cam.current = true
	car_cam.current = false
	driver_ref.get("weapon_mount").call("_emit_ui")
	driver_ref = null

func _find_clear_exit() -> Variant:
	var capsule := driver_ref.get_node("CollisionShape3D") as CollisionShape3D
	var space := get_world_3d().direct_space_state
	var opposite := exit_point.position
	opposite.x = -opposite.x
	var clearance := PhysicsShapeQueryParameters3D.new()
	clearance.shape = capsule.shape
	clearance.collision_mask = driver_ref.collision_mask
	clearance.exclude = [driver_ref.get_rid()]

	for candidate: Vector3 in [exit_point.global_position, to_global(opposite)]:
		var ray := PhysicsRayQueryParameters3D.create(
			candidate + Vector3.UP * 1.25, candidate - Vector3.UP * 2.0, 1, [get_rid()]
		)
		var ground := space.intersect_ray(ray)
		if ground.is_empty() or ground.normal.dot(Vector3.UP) < 0.75:
			continue
		var feet: Vector3 = ground.position + Vector3.UP * 0.05
		clearance.transform = Transform3D(Basis.IDENTITY, feet + capsule.position)
		if space.intersect_shape(clearance, 1).is_empty():
			return feet
	return null

func _physics_process(delta: float) -> void:
	# Safety net: never fall into the void forever
	if global_position.y < -12.0:
		_recover_car(last_safe_pos + Vector3(0, 1.8, 0), last_safe_yaw)
	elif global_transform.basis.y.dot(Vector3.UP) > 0.7 and wheel_rl.is_in_contact() and wheel_rr.is_in_contact():
		last_safe_pos = global_position
		last_safe_yaw = global_rotation.y

	# Car-vs-NPC real impact detection (even at moderate speed!)
	var spd_ms := linear_velocity.length()
	if spd_ms > 2.2:
		for npc in get_tree().get_nodes_in_group("pedestrians"):
			if not (npc is Node3D):
				continue
			var n := npc as Node3D
			if n.get("is_dead") == true:
				continue
			var d := global_position.distance_to(n.global_position)
			if d < 2.65:
				var knock := (n.global_position - global_position).normalized()
				knock.y = 0.55
				if n.has_method("hit_by_car"):
					n.call("hit_by_car", knock.normalized() * maxf(spd_ms * 1.1, 8.0))

	if not is_driven:
		if GameManager.player != null and GameManager.active_vehicle == null:
			var dist := global_position.distance_to(GameManager.player.global_position)
			if dist <= enter_distance:
				if not prompt_shown:
					GameManager.set_interaction_prompt("[F]  DRIVE %s" % name.to_upper())
					prompt_shown = true
			elif prompt_shown:
				GameManager.set_interaction_prompt("")
				prompt_shown = false
		return

	if GameManager.is_paused:
		return

	var throttle := Input.get_axis("move_backward", "move_forward")
	var steer_in := Input.get_axis("move_right", "move_left")
	var handbrake := Input.is_action_pressed("jump")
	var boost_req := Input.is_action_pressed("sprint") and throttle > 0.1

	var speed_kmh := spd_ms * 3.6
	var steer_factor := clampf(1.0 - (speed_kmh / 300.0) * 0.62, 0.35, 1.0)
	steering = lerpf(steering, steer_in * max_steer_angle * steer_factor, 7.5 * delta)

	var using_nitro := false
	if boost_req and nitro > 2.0:
		using_nitro = true
		nitro = maxf(0.0, nitro - 28.0 * delta)
	else:
		nitro = minf(100.0, nitro + 10.0 * delta)

	var force_mult := boost_force_multiplier if using_nitro else 1.0
	if absf(throttle) > 0.05:
		if throttle > 0.0 and speed_kmh < (320.0 if using_nitro else 255.0):
			engine_force = throttle * max_engine_force * force_mult
			brake = 0.0
		elif throttle < 0.0:
			var fwd_dot := linear_velocity.dot(global_transform.basis.z)
			if fwd_dot > 1.5:
				engine_force = 0.0
				brake = max_brake_force
			else:
				engine_force = throttle * max_engine_force * 0.65
				brake = 0.0
		else:
			engine_force = 0.0
			brake = 6.0
	else:
		engine_force = 0.0
		brake = 10.0

	if handbrake:
		brake = max_brake_force * 1.4
		wheel_rl.wheel_friction_slip = 1.6
		wheel_rr.wheel_friction_slip = 1.6
	else:
		wheel_rl.wheel_friction_slip = 3.2
		wheel_rr.wheel_friction_slip = 3.2

	var target_fov := 68.0 + clampf(speed_kmh / 260.0, 0.0, 1.0) * 16.0 + (6.0 if using_nitro else 0.0)
	car_cam.fov = lerpf(car_cam.fov, target_fov, 6.0 * delta)
	cam_pivot.rotation = Vector3(cam_pitch, lerpf(cam_pivot.rotation.y, cam_yaw, 8.0 * delta), 0.0)
	cam_yaw = lerpf(cam_yaw, 0.0, 1.5 * delta)
	if engine_audio != null:
		var target_pitch := clampf(0.78 + speed_kmh / 115.0 + absf(throttle) * 0.14 + (0.28 if using_nitro else 0.0), 0.72, 2.25)
		engine_audio.pitch_scale = lerpf(engine_audio.pitch_scale, target_pitch, clampf(delta * 8.0, 0.0, 1.0))

	var gear := _compute_gear(throttle, speed_kmh)
	GameManager.emit_vehicle_state(true, speed_kmh, gear, nitro)

func _compute_gear(throttle: float, speed_kmh: float) -> String:
	var fwd_dot := linear_velocity.dot(global_transform.basis.z)
	if global_transform.basis.y.dot(Vector3.UP) < 0.4:
		return "X"
	if fwd_dot < -1.5:
		return "R"
	if speed_kmh < 2.0 and absf(throttle) < 0.05:
		return "N"
	if speed_kmh < 45.0: return "1"
	if speed_kmh < 85.0: return "2"
	if speed_kmh < 130.0: return "3"
	if speed_kmh < 175.0: return "4"
	if speed_kmh < 225.0: return "5"
	return "6"

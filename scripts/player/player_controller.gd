extends CharacterBody3D

@export var walk_speed: float = 2.5
@export var sprint_speed: float = 6.4
@export var acceleration: float = 13.0
@export var deceleration: float = 15.0
@export var air_control: float = 4.5
@export var rotation_speed: float = 11.0
@export var jump_velocity: float = 6.6

@onready var visual_root: Node3D = $VisualRoot
@onready var camera_pivot: Node3D = $CameraPivot
@onready var cam_node: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var weapon_mount := $VisualRoot/WeaponMount

const FOOTSTEP_SFX_PATH := "res://assets/audio/ktm/footstep.wav"

var anim_player: AnimationPlayer = null
var current_anim: String = ""
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity") as float
var sprint_blend: float = 0.0
var last_grounded_position: Vector3
var footstep_audio: AudioStreamPlayer3D = null
var footstep_timer: float = 0.0

func _ready() -> void:
	GameManager.player = self
	visual_root.rotation.y = PI
	last_grounded_position = global_position
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if ResourceLoader.exists(FOOTSTEP_SFX_PATH):
		footstep_audio = AudioStreamPlayer3D.new()
		footstep_audio.stream = load(FOOTSTEP_SFX_PATH) as AudioStream
		footstep_audio.volume_db = -14.0
		footstep_audio.max_distance = 22.0
		add_child(footstep_audio)
	_find_animation_player(visual_root)
	if anim_player != null:
		for n in anim_player.get_animation_list():
			var a := anim_player.get_animation(n)
			if a != null and (n.to_lower().contains("idle") or n.to_lower().contains("walk") or n.to_lower().contains("run")):
				a.loop_mode = Animation.LOOP_LINEAR
		_play_anim("Idle", 0.0)

func _find_animation_player(node: Node) -> void:
	if node is AnimationPlayer:
		anim_player = node
		return
	for child in node.get_children():
		_find_animation_player(child)
		if anim_player != null:
			return

func _play_anim(target: String, blend: float = 0.16) -> void:
	if anim_player == null:
		return
	var resolved := ""
	if anim_player.has_animation(target):
		resolved = target
	else:
		for n in anim_player.get_animation_list():
			if n.to_lower().contains(target.to_lower()):
				resolved = n
				break
	if resolved == "" or current_anim == resolved:
		return
	current_anim = resolved
	anim_player.play(resolved, blend)

func _physics_process(delta: float) -> void:
	if GameManager.is_paused:
		return

	if global_position.y < -12.0:
		global_position = last_grounded_position + Vector3.UP * 0.2
		velocity = Vector3.ZERO

	if not is_on_floor():
		velocity.y -= gravity * delta

	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity
		_play_anim("Jump", 0.08)

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var cam_basis := camera_pivot.global_transform.basis
	var forward := -cam_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right := cam_basis.x
	right.y = 0.0
	right = right.normalized()

	var move_dir := (right * input_dir.x + forward * (-input_dir.y)).normalized()
	var is_sprinting := Input.is_action_pressed("sprint") and move_dir.length() > 0.1
	var target_speed := sprint_speed if is_sprinting else walk_speed
	var target_vel := move_dir * target_speed

	var accel := (acceleration if move_dir.length() > 0.05 else deceleration) if is_on_floor() else air_control
	velocity.x = move_toward(velocity.x, target_vel.x, accel * delta * 3.0)
	velocity.z = move_toward(velocity.z, target_vel.z, accel * delta * 3.0)

	move_and_slide()
	if is_on_floor():
		last_grounded_position = global_position

	if move_dir.length() > 0.1 and not weapon_mount.is_aiming():
		var target_yaw := atan2(move_dir.x, move_dir.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, rotation_speed * delta)

	var actual_velocity := get_real_velocity()
	var horiz_speed := Vector2(actual_velocity.x, actual_velocity.z).length()
	var sprinting_now := is_sprinting and horiz_speed > walk_speed + 0.2 and is_on_floor()
	sprint_blend = lerpf(sprint_blend, 1.0 if sprinting_now else 0.0, 9.0 * delta)
	if not is_on_floor():
		_play_anim("Jump", 0.10)
	elif sprinting_now:
		_play_anim("Run", 0.14)
	elif horiz_speed > 0.35:
		_play_anim("Walk", 0.18)
	else:
		_play_anim("Idle", 0.22)
	if anim_player != null:
		if current_anim in ["Walk", "Run"]:
			var animation_speed := sprint_speed if sprinting_now else walk_speed
			anim_player.speed_scale = clampf(horiz_speed / animation_speed, 0.65, 1.18)
		else:
			anim_player.speed_scale = 1.0

	if GameManager.active_vehicle == null:
		var target_fov := 48.0 if weapon_mount.is_aiming() else 61.0 + 7.0 * sprint_blend
		cam_node.fov = lerpf(cam_node.fov, target_fov, 8.0 * delta)
		if is_on_floor() and horiz_speed > 0.65 and footstep_audio != null:
			footstep_timer -= delta
			if footstep_timer <= 0.0:
				footstep_audio.pitch_scale = randf_range(0.92, 1.12)
				footstep_audio.play()
				footstep_timer = 0.28 if sprinting_now else 0.48
		else:
			footstep_timer = 0.12

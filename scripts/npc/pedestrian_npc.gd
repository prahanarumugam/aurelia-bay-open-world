extends CharacterBody3D

@export var walk_speed: float = 1.65
@export var pause_chance: float = 0.25
@export var is_static_contact: bool = false
@export var is_hostile_target: bool = false
@export var max_hp: float = 100.0

var waypoints: Array[Vector3] = []
var current_wp: int = 0
var pause_timer: float = 0.0
var anim_player: AnimationPlayer = null
var current_anim: String = ""
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity") as float

var hp: float = 100.0
var is_dead: bool = false
var ragdoll_vel: Vector3 = Vector3.ZERO
var fall_progress: float = 0.0
var respawn_timer: float = 0.0
var spawn_pos: Vector3 = Vector3.ZERO
var hit_flash_timer: float = 0.0
var animation_lod_timer := 0.0

@onready var visual_root: Node3D = $VisualRoot
@onready var col_shape: CollisionShape3D = $CollisionShape3D

func _ready() -> void:
	add_to_group("pedestrians")
	hp = max_hp
	spawn_pos = global_position
	_find_anim_player(visual_root)
	if anim_player != null:
		for n in anim_player.get_animation_list():
			var a := anim_player.get_animation(n)
			if a != null and (n.to_lower().contains("walk") or n.to_lower().contains("idle")):
				a.loop_mode = Animation.LOOP_LINEAR
		_play_anim("Idle", 0.0)

func apply_outfit(jacket_col: Color, pants_col: Color, accent_col: Color) -> void:
	_recolor_recursive(visual_root, jacket_col, pants_col, accent_col)

func _recolor_recursive(node: Node, jacket_col: Color, _pants_col: Color, accent_col: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var lname := mi.name.to_lower()
			var base_mat := mi.get_active_material(0)
			if base_mat is StandardMaterial3D:
				var m := (base_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				if lname.contains("visor"):
					m.albedo_color = accent_col
					m.emission_enabled = true
					m.emission = accent_col
					m.emission_energy_multiplier = 0.8
				else:
					m.albedo_color = jacket_col.lerp(Color.WHITE, 0.35)
				mi.material_override = m
	for c in node.get_children():
		_recolor_recursive(c, jacket_col, _pants_col, accent_col)

func _find_anim_player(node: Node) -> void:
	if node is AnimationPlayer:
		anim_player = node
		return
	for c in node.get_children():
		_find_anim_player(c)
		if anim_player != null:
			return

func _play_anim(target: String, blend: float = 0.2) -> void:
	if anim_player == null:
		return
	var resolved := ""
	for n in anim_player.get_animation_list():
		if n.to_lower().contains(target.to_lower()):
			resolved = n
			break
	if resolved == "" or resolved == current_anim:
		return
	current_anim = resolved
	anim_player.play(resolved, blend)

func take_damage(amount: float, knock_dir: Vector3 = Vector3.ZERO) -> void:
	if is_dead:
		return
	hp -= amount
	hit_flash_timer = 0.14
	if knock_dir.length() > 0.05:
		ragdoll_vel = knock_dir.normalized() * 3.5
		ragdoll_vel.y = 1.6
	if hp <= 0.0:
		_die(ragdoll_vel if ragdoll_vel.length() > 0.5 else Vector3(0, 2.0, -2.0))

func hit_by_car(impact_vel: Vector3) -> void:
	if is_dead:
		return
	hp = 0.0
	_die(impact_vel)

func _die(launch_vel: Vector3) -> void:
	is_dead = true
	ragdoll_vel = launch_vel
	col_shape.disabled = true
	respawn_timer = 14.0 if not is_hostile_target else 9999.0
	if anim_player != null:
		anim_player.pause()
	GameManager.add_kill()
	var reward := 500 if is_hostile_target else 150
	GameManager.add_cash(reward)
	GameManager.show_toast(("TARGET ELIMINATED  +$%d" if is_hostile_target else "NPC DOWN  +$%d") % reward)

func _respawn() -> void:
	is_dead = false
	hp = max_hp
	fall_progress = 0.0
	ragdoll_vel = Vector3.ZERO
	visual_root.rotation.x = 0.0
	visual_root.rotation.z = 0.0
	visual_root.position = Vector3.ZERO
	col_shape.disabled = false
	global_position = spawn_pos
	if anim_player != null:
		_play_anim("Idle", 0.0)

func _physics_process(delta: float) -> void:
	if is_dead:
		# Tumble / knockback physics on death
		if ragdoll_vel.length() > 0.15 or not is_on_floor():
			ragdoll_vel.y -= gravity * delta
			global_position += ragdoll_vel * delta
			if global_position.y <= spawn_pos.y:
				global_position.y = spawn_pos.y
				ragdoll_vel.y = 0.0
				ragdoll_vel.x *= 0.78
				ragdoll_vel.z *= 0.78
		fall_progress = minf(1.0, fall_progress + delta * 4.5)
		visual_root.rotation.x = lerpf(0.0, deg_to_rad(-88.0), fall_progress)
		visual_root.position.y = lerpf(0.0, 0.22, fall_progress)
		if not is_hostile_target:
			respawn_timer -= delta
			if respawn_timer <= 0.0:
				_respawn()
		return

	animation_lod_timer -= delta
	if anim_player != null and animation_lod_timer <= 0.0:
		animation_lod_timer = 0.38
		var camera := get_viewport().get_camera_3d()
		if camera != null:
			var range_meters := 85.0 if anim_player.active else 76.0
			anim_player.active = camera.global_position.distance_squared_to(global_position) < range_meters * range_meters

	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	if is_static_contact or waypoints.is_empty():
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		_play_anim("Idle", 0.2)
		return

	if pause_timer > 0.0:
		pause_timer -= delta
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		_play_anim("Idle", 0.2)
		return

	var target := waypoints[current_wp]
	var to_target := target - global_position
	to_target.y = 0.0
	if to_target.length() < 0.7:
		current_wp = (current_wp + 1) % waypoints.size()
		if randf() < pause_chance:
			pause_timer = randf_range(1.2, 2.8)
		return

	var dir := to_target.normalized()
	velocity.x = dir.x * walk_speed
	velocity.z = dir.z * walk_speed
	move_and_slide()

	var target_yaw := atan2(dir.x, dir.z)
	visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, 6.0 * delta)
	_play_anim("Walk", 0.2)

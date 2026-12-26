extends Node3D

const ModelFitScript := preload("res://scripts/systems/model_fit.gd")
const GunAimModScript := preload("res://scripts/player/gun_aim_modifier.gd")
enum WeaponType { NONE, PISTOL, RIFLE, SHOTGUN, SMG, RPG }

@export var pistol_model: Node3D
@export var rifle_model: Node3D
@export var camera_node: Camera3D
@export var player_visual: Node3D
@export var firearm_on_left := false

var current_weapon: int = WeaponType.PISTOL
var fire_cooldown: float = 0.0
var reload_timer: float = 0.0

var mag_ammo := {WeaponType.PISTOL: 12, WeaponType.RIFLE: 30, WeaponType.SHOTGUN: 8, WeaponType.SMG: 32, WeaponType.RPG: 1}
var max_mag := {WeaponType.PISTOL: 12, WeaponType.RIFLE: 30, WeaponType.SHOTGUN: 8, WeaponType.SMG: 32, WeaponType.RPG: 1}
var reserve_ammo := {WeaponType.PISTOL: 84, WeaponType.RIFLE: 150, WeaponType.SHOTGUN: 32, WeaponType.SMG: 160, WeaponType.RPG: 8}
var fire_rate := {WeaponType.PISTOL: 0.22, WeaponType.RIFLE: 0.095, WeaponType.SHOTGUN: 0.62, WeaponType.SMG: 0.072, WeaponType.RPG: 1.15}
var damage_map := {WeaponType.PISTOL: 38.0, WeaponType.RIFLE: 26.0, WeaponType.SHOTGUN: 95.0, WeaponType.SMG: 20.0, WeaponType.RPG: 260.0}

var shotgun_model: Node3D = null
var smg_model: Node3D = null
var rpg_model: Node3D = null
var shotgun_muzzle: Marker3D = null
var smg_muzzle: Marker3D = null
var rpg_muzzle: Marker3D = null

var muzzle_light: OmniLight3D = null
var pistol_muzzle: Marker3D
var rifle_muzzle: Marker3D
var gunshot_sfx: AudioStreamPlayer = null
var muzzle_timer: float = 0.0
var attached_to_bone: bool = false
var recoil_kick: float = 0.0
var aim_blend: float = 0.0
var aim_mod: GunAimModifier

func _ready() -> void:
	muzzle_light = OmniLight3D.new()
	muzzle_light.light_color = Color(1.0, 0.80, 0.35)
	muzzle_light.light_energy = 4.5
	muzzle_light.omni_range = 6.5
	muzzle_light.visible = false
	add_child(muzzle_light)

	gunshot_sfx = AudioStreamPlayer.new()
	var sfx_path := "res://assets/defy_assets/sounds/gun.wav"
	if ResourceLoader.exists(sfx_path):
		gunshot_sfx.stream = load(sfx_path)
	gunshot_sfx.volume_db = -4.0
	add_child(gunshot_sfx)

	# Asset-space grip and muzzle landmarks measured on the imported meshes.
	pistol_muzzle = _fit_gripped_model(pistol_model, 0.23, PI * 0.5,
		Vector3(153.0, -70.0, 1.0), Vector3(-230.0, 108.0, 1.0))
	rifle_muzzle = _fit_gripped_model(rifle_model, 0.82, -PI * 0.5,
		Vector3(4.314, 0.062, 0.380), Vector3(5.637, 0.229, 0.380))
	shotgun_muzzle = _load_extra_weapon("res://assets/defy_assets/weapons/remington_870_shotgun.glb", "Shotgun", 0.92, -PI * 0.5)
	smg_muzzle = _load_extra_weapon("res://assets/defy_assets/weapons/ump_45mm.glb", "SMG", 0.58, -PI * 0.5)
	rpg_muzzle = _load_extra_weapon("res://assets/defy_assets/weapons/rpg-7.glb", "RPG", 1.08, -PI * 0.5)
	call_deferred("_attach_to_hand_bone")
	_equip(WeaponType.PISTOL)

func _load_extra_weapon(path: String, node_name: String, target_len: float, yaw: float) -> Marker3D:
	if not ResourceLoader.exists(path):
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate() as Node3D
	inst.name = node_name
	inst.visible = false
	add_child(inst)
	ModelFitScript.fit_by_max_dim(inst, target_len, 0.0)
	inst.rotation.y += yaw
	var marker := Marker3D.new()
	marker.name = "Muzzle"
	marker.position = Vector3(0.0, 0.08, target_len * 0.6)
	inst.add_child(marker)
	match node_name:
		"Shotgun": shotgun_model = inst
		"SMG": smg_model = inst
		"RPG": rpg_model = inst
	return marker

func refill_all_ammo() -> void:
	for k in max_mag.keys():
		mag_ammo[k] = max_mag[k]
		reserve_ammo[k] = 999 if k != WeaponType.RPG else 40
	_emit_ui()

func _fit_gripped_model(model: Node3D, length: float, yaw: float, grip: Vector3, muzzle: Vector3) -> Marker3D:
	if model == null:
		return null
	var bounds := ModelFitScript._gather_aabb(model, Transform3D.IDENTITY, AABB(), false)
	var box: AABB = bounds["box"]
	if not bounds["has"] or box.size.x < 0.0001:
		return null

	var model_basis := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * (length / box.size.x))
	model.transform = Transform3D(model_basis, -(model_basis * grip))
	var marker := Marker3D.new()
	marker.name = "Muzzle"
	marker.position = muzzle
	model.add_child(marker)
	return marker

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var found := _find_skeleton(c)
		if found != null:
			return found
	return null

func _attach_to_hand_bone() -> void:
	if attached_to_bone or player_visual == null:
		return
	var skel := _find_skeleton(player_visual)
	if skel == null:
		return
	var side := "Left" if firearm_on_left else "Right"
	var hand_idx := skel.find_bone(side + "Hand")
	var upper_idx := skel.find_bone(side + "Arm")
	if upper_idx < 0:
		upper_idx = skel.find_bone(side + "UpperArm")
	var fore_idx := skel.find_bone(side + "ForeArm")
	if hand_idx < 0 or upper_idx < 0 or fore_idx < 0:
		push_warning("Player rig has no usable firearm socket")
		return

	var bone_attach := BoneAttachment3D.new()
	bone_attach.name = side + "HandAttachment"
	bone_attach.bone_name = skel.get_bone_name(hand_idx)
	skel.add_child(bone_attach)

	aim_mod = GunAimModScript.new()
	aim_mod.name = "GunAimModifier"
	aim_mod.upper_arm = upper_idx
	aim_mod.forearm = fore_idx
	aim_mod.hand = hand_idx
	var support_side := "Right" if firearm_on_left else "Left"
	aim_mod.support_upper = skel.find_bone(support_side+"Arm")
	if aim_mod.support_upper<0: aim_mod.support_upper=skel.find_bone(support_side+"UpperArm")
	aim_mod.support_fore = skel.find_bone(support_side+"ForeArm")
	aim_mod.support_hand = skel.find_bone(support_side+"Hand")
	aim_mod.side = 1.0 if firearm_on_left else -1.0
	var hand_rest := skel.get_bone_global_rest(hand_idx)
	aim_mod.hand_rest_basis = hand_rest.basis.orthonormalized()
	var grip := Vector3(0.0, 0.051, 0.0)
	var knuckle := skel.find_bone(side + "HandMiddle1")
	if knuckle >= 0:
		var rest_knuckle := skel.get_bone_global_rest(knuckle).origin
		grip = (hand_rest.affine_inverse() * rest_knuckle) * 0.77
		var palm := (rest_knuckle - hand_rest.origin).normalized()
		var lowered_palm := Vector3(0.0, -0.78, 0.63).normalized()
		aim_mod.hand_rest_basis = Basis(Quaternion(palm, lowered_palm)) * aim_mod.hand_rest_basis
	skel.add_child(aim_mod)

	reparent(bone_attach, false)
	transform = Transform3D(aim_mod.hand_rest_basis.inverse(), grip)
	attached_to_bone = true
	_equip(current_weapon)

func _unhandled_input(event: InputEvent) -> void:
	if GameManager.is_paused or GameManager.active_vehicle != null:
		return
	if event is InputEventKey and event.pressed:
		match event.physical_keycode:
			KEY_1: _equip(WeaponType.NONE)
			KEY_2: _equip(WeaponType.PISTOL)
			KEY_3: _equip(WeaponType.RIFLE)
			KEY_4: _equip(WeaponType.SHOTGUN)
			KEY_5: _equip(WeaponType.SMG)
			KEY_6: _equip(WeaponType.RPG)
			KEY_R: _start_reload()

func _equip(w: int) -> void:
	current_weapon = w
	reload_timer = 0.0
	if pistol_model != null:
		pistol_model.visible = attached_to_bone and pistol_muzzle != null and w == WeaponType.PISTOL
	if rifle_model != null:
		rifle_model.visible = attached_to_bone and rifle_muzzle != null and w == WeaponType.RIFLE
	if shotgun_model != null:
		shotgun_model.visible = attached_to_bone and shotgun_muzzle != null and w == WeaponType.SHOTGUN
	if smg_model != null:
		smg_model.visible = attached_to_bone and smg_muzzle != null and w == WeaponType.SMG
	if rpg_model != null:
		rpg_model.visible = attached_to_bone and rpg_muzzle != null and w == WeaponType.RPG
	_emit_ui()

func _start_reload() -> void:
	if current_weapon == WeaponType.NONE or reload_timer > 0.0:
		return
	if mag_ammo[current_weapon] >= max_mag[current_weapon] or reserve_ammo[current_weapon] <= 0:
		return
	reload_timer = 1.0 if current_weapon in [WeaponType.PISTOL, WeaponType.SMG] else 1.45
	GameManager.show_toast("RELOADING...")

func _emit_ui() -> void:
	match current_weapon:
		WeaponType.NONE: GameManager.emit_weapon_state("UNARMED", 0, 0, false)
		WeaponType.PISTOL: GameManager.emit_weapon_state("BERETTA 9MM", mag_ammo[current_weapon], reserve_ammo[current_weapon], true)
		WeaponType.RIFLE: GameManager.emit_weapon_state("AK-47", mag_ammo[current_weapon], reserve_ammo[current_weapon], true)
		WeaponType.SHOTGUN: GameManager.emit_weapon_state("REMINGTON 870", mag_ammo[current_weapon], reserve_ammo[current_weapon], true)
		WeaponType.SMG: GameManager.emit_weapon_state("UMP-45 SMG", mag_ammo[current_weapon], reserve_ammo[current_weapon], true)
		WeaponType.RPG: GameManager.emit_weapon_state("RPG-7", mag_ammo[current_weapon], reserve_ammo[current_weapon], true)

func _process(delta: float) -> void:
	if GameManager.active_vehicle != null or GameManager.is_paused:
		GameManager.emit_crosshair_target(false)
		return

	if muzzle_timer > 0.0:
		muzzle_timer -= delta
		if muzzle_timer <= 0.0:
			muzzle_light.visible = false

	if fire_cooldown > 0.0:
		fire_cooldown -= delta

	if reload_timer > 0.0:
		reload_timer -= delta
		if reload_timer <= 0.0:
			var need: int = max_mag[current_weapon] - mag_ammo[current_weapon]
			var take: int = mini(need, reserve_ammo[current_weapon])
			mag_ammo[current_weapon] += take
			reserve_ammo[current_weapon] -= take
			_emit_ui()

	var aiming := is_aiming()
	if aiming and player_visual != null and camera_node != null:
		var fwd := -camera_node.global_transform.basis.z
		player_visual.rotation.y = lerp_angle(player_visual.rotation.y, atan2(fwd.x, fwd.z), minf(1.0,14.0 * delta))

	var on_enemy := false
	if current_weapon != WeaponType.NONE and camera_node != null:
		var hit := _raycast_aim(120.0)
		if hit.has("collider") and hit["collider"] is Node and (hit["collider"] as Node).is_in_group("pedestrians"):
			if hit["collider"].get("is_dead") != true:
				on_enemy = true
	GameManager.emit_crosshair_target(on_enemy)

	# Smooth procedural gun-hold / aiming arm animation + recoil kick!
	recoil_kick = maxf(0.0, recoil_kick - delta * 6.5)
	var target_blend := 1.0 if current_weapon != WeaponType.NONE else 0.0
	aim_blend = lerpf(aim_blend, target_blend, minf(1.0,12.0 * delta))
	_apply_hold_gun_pose(aiming)

	if _active_muzzle() != null and attached_to_bone and reload_timer <= 0.0 and fire_cooldown <= 0.0:
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			if mag_ammo[current_weapon] > 0:
				_fire()
			else:
				_start_reload()

func is_aiming() -> bool:
	return attached_to_bone and current_weapon != WeaponType.NONE and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)

func _active_muzzle() -> Marker3D:
	match current_weapon:
		WeaponType.PISTOL: return pistol_muzzle
		WeaponType.RIFLE: return rifle_muzzle
		WeaponType.SHOTGUN: return shotgun_muzzle
		WeaponType.SMG: return smg_muzzle
		WeaponType.RPG: return rpg_muzzle
	return null

func _raycast_aim(max_dist: float) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var origin := camera_node.global_position
	var end := origin - camera_node.global_transform.basis.z * max_dist
	var q := PhysicsRayQueryParameters3D.create(origin, end)
	q.collision_mask = 1 | 4 | 8
	var exclude: Array[RID] = []
	if GameManager.player != null and GameManager.player is CollisionObject3D:
		exclude.append((GameManager.player as CollisionObject3D).get_rid())
	q.exclude = exclude
	return space.intersect_ray(q)

func _fire() -> void:
	fire_cooldown = fire_rate[current_weapon]
	mag_ammo[current_weapon] -= 1
	_emit_ui()

	if player_visual != null and camera_node != null:
		var fwd := -camera_node.global_transform.basis.z
		player_visual.rotation.y = atan2(fwd.x, fwd.z)

	var muzzle_pos := _active_muzzle().global_position
	muzzle_light.global_position = muzzle_pos
	muzzle_light.visible = true
	muzzle_timer = 0.055
	recoil_kick = 1.0 if current_weapon == WeaponType.PISTOL else 0.65
	if gunshot_sfx != null and gunshot_sfx.stream != null:
		gunshot_sfx.pitch_scale = randf_range(0.94, 1.08)
		gunshot_sfx.play()

	var hit := _raycast_aim(140.0)
	var end_pt := camera_node.global_position - camera_node.global_transform.basis.z * 110.0
	if hit.has("position"):
		end_pt = hit["position"]
		var col = hit.get("collider")
		if col is Node and (col as Node).is_in_group("pedestrians"):
			var knock := (end_pt - camera_node.global_position).normalized()
			if col.has_method("take_damage"):
				col.call("take_damage", damage_map[current_weapon], knock)
		_spawn_spark(end_pt)

	_spawn_tracer(muzzle_pos, end_pt)

func _apply_hold_gun_pose(ads_active: bool) -> void:
	if aim_mod == null:
		return
	aim_mod.pose_blend = aim_blend
	aim_mod.is_aiming = ads_active
	aim_mod.recoil = recoil_kick
	aim_mod.is_rifle = current_weapon in [WeaponType.RIFLE, WeaponType.SHOTGUN, WeaponType.SMG, WeaponType.RPG]
	if camera_node != null:
		var camera_forward := -camera_node.global_basis.z
		aim_mod.aim_elevation = clampf(camera_forward.y, -0.65, 0.65)

func _spawn_tracer(a: Vector3, b: Vector3) -> void:
	var dist := a.distance_to(b)
	if dist < 0.2:
		return
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.028, 0.028, dist)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.88, 0.32)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.82, 0.22)
	mat.emission_energy_multiplier = 4.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = mat

	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	get_tree().current_scene.add_child(mi)
	mi.global_position = (a + b) * 0.5
	mi.look_at(b, Vector3.UP)
	get_tree().create_timer(0.05).timeout.connect(mi.queue_free)

func _spawn_spark(pos: Vector3) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.14
	mesh.height = 0.28
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.55, 0.14)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.45, 0.10)
	mat.emission_energy_multiplier = 4.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	get_tree().current_scene.add_child(mi)
	mi.global_position = pos
	get_tree().create_timer(0.09).timeout.connect(mi.queue_free)

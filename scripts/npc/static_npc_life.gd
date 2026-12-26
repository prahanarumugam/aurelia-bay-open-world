extends StaticBody3D

var is_dead: bool = false
var hp: float = 100.0
var t: float = 0.0
var base_y: float = 0.86
var base_scale: Vector3 = Vector3.ONE
var fall_p: float = 0.0
var respawn_t: float = 0.0

@onready var visual: Node3D = $Visual

func _ready() -> void:
	add_to_group("pedestrians")
	base_y = global_position.y
	if visual != null:
		base_scale = visual.scale

func take_damage(amount: float, _knock_dir: Vector3 = Vector3.ZERO) -> void:
	if is_dead:
		return
	hp -= amount
	if hp <= 0.0:
		_die()

func hit_by_car(_vel: Vector3) -> void:
	if is_dead:
		return
	_die()

func _die() -> void:
	is_dead = true
	respawn_t = 12.0
	var col := get_node_or_null("Collision") as CollisionShape3D
	if col != null:
		col.disabled = true
	GameManager.add_kill()
	GameManager.add_cash(150)
	GameManager.show_toast("NPC DOWN  +$150")

func _process(delta: float) -> void:
	if is_dead:
		fall_p = minf(1.0, fall_p + delta * 4.5)
		if visual != null:
			visual.rotation.x = lerpf(0.0, deg_to_rad(-88.0), fall_p)
		respawn_t -= delta
		if respawn_t <= 0.0:
			is_dead = false
			hp = 100.0
			fall_p = 0.0
			if visual != null:
				visual.rotation.x = 0.0
			var col := get_node_or_null("Collision") as CollisionShape3D
			if col != null:
				col.disabled = false
		return

	t += delta
	if visual != null:
		# Subtle breathing & slight idle sway so the character feels alive!
		var breath := sin(t * 2.1) * 0.018
		visual.scale = Vector3(base_scale.x * (1.0 - breath * 0.3), base_scale.y * (1.0 + breath), base_scale.z * (1.0 - breath * 0.3))
		visual.rotation.z = sin(t * 1.1) * 0.015

	# Smoothly turn to face the player when nearby
	var actor: Node3D = GameManager.active_vehicle if GameManager.active_vehicle != null else GameManager.player
	if actor != null:
		var d := global_position.distance_to(actor.global_position)
		if d < 14.0:
			var to_p := actor.global_position - global_position
			var target_yaw := atan2(to_p.x, to_p.z)
			rotation.y = lerp_angle(rotation.y, target_yaw, 2.5 * delta)

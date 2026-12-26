extends Node

# Real GTA-style live keyboard cheat code engine. Type codes anytime during gameplay!
# Case-insensitive buffer; triggers instant toast + chime + gameplay effect.

const VEHICLE_SCENES := {
	"SPAWNGT": "res://scenes/vehicles/luxury_gt.tscn",
	"SPAWNCAR": "res://scenes/vehicles/sport_coupe.tscn",
	"SPAWNSUV": "res://scenes/vehicles/suv.tscn",
	"SPAWNPICKUP": "res://scenes/vehicles/pickup.tscn",
	"SPAWNPD": "res://scenes/vehicles/police_cruiser.tscn",
	"SPAWNCAB": "res://scenes/vehicles/yellow_cab.tscn",
	"SPAWNVAN": "res://scenes/vehicles/vintage_van.tscn",
	"SPAWNAPEX": "res://scenes/vehicles/supercar_apex.tscn",
}

var _buffer := ""
var _moon_gravity := false
var _super_speed := false
var _default_gravity := 9.8


func _ready() -> void:
	_default_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity"))


func _unhandled_input(event: InputEvent) -> void:
	if GameManager.is_paused:
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var ke := event as InputEventKey
	var code := ke.unicode
	if code >= 65 and code <= 90:
		_push_char(char(code))
	elif code >= 97 and code <= 122:
		_push_char(char(code - 32))


func _push_char(ch: String) -> void:
	_buffer = (_buffer + ch).right(16)
	for code in VEHICLE_SCENES.keys():
		if _buffer.ends_with(code):
			_spawn_vehicle(code, VEHICLE_SCENES[code])
			_buffer = ""
			return
	if _buffer.ends_with("HESOYAM"):
		GameManager.set_health(GameManager.player_max_health)
		GameManager.add_cash(25000)
		_toast("CHEAT: HESOYAM • FULL HP + Rs 25,000")
	elif _buffer.ends_with("FULLCLIP") or _buffer.ends_with("UZUMYMW"):
		var wp := _get_weapon_mount()
		if wp != null and wp.has_method("refill_all_ammo"):
			wp.call("refill_all_ammo")
		_toast("CHEAT: FULL ARSENAL • MAX AMMO")
	elif _buffer.ends_with("NITRO") or _buffer.ends_with("SPEEDY"):
		var car := GameManager.active_vehicle
		if car != null:
			if "nitro" in car:
				car.set("nitro", 100.0)
			if car is RigidBody3D:
				var rb := car as RigidBody3D
				rb.linear_velocity += rb.global_transform.basis.z * 22.0
		_toast("CHEAT: NITRO TURBO SURGE")
	elif _buffer.ends_with("RAIN") or _buffer.ends_with("ALOVEP"):
		_set_rain(true)
		_toast("CHEAT: MONSOON RAIN + WET STREETS")
	elif _buffer.ends_with("SUNNY") or _buffer.ends_with("AFZLLQLL"):
		_set_rain(false)
		_set_dusk(false)
		GameManager.current_time_hours = 14.5
		_toast("CHEAT: CLEAR SUNNY SKY")
	elif _buffer.ends_with("NIGHT"):
		_set_dusk(true)
		GameManager.current_time_hours = 21.5
		_toast("CHEAT: NIGHT LIGHTS ON")
	elif _buffer.ends_with("DAY"):
		_set_dusk(false)
		GameManager.current_time_hours = 14.0
		_toast("CHEAT: BRIGHT DAYTIME")
	elif _buffer.ends_with("MOON"):
		_moon_gravity = not _moon_gravity
		if GameManager.player != null and "gravity" in GameManager.player:
			GameManager.player.set("gravity", _default_gravity * (0.28 if _moon_gravity else 1.0))
		_toast("CHEAT: MOON GRAVITY " + ("ON" if _moon_gravity else "OFF"))
	elif _buffer.ends_with("FAST"):
		_super_speed = not _super_speed
		if GameManager.player != null and "sprint_speed" in GameManager.player:
			GameManager.player.set("sprint_speed", 14.0 if _super_speed else 6.4)
		_toast("CHEAT: SUPER SPRINT " + ("ON" if _super_speed else "OFF"))
	elif _buffer.ends_with("KILLALL") or _buffer.ends_with("BOOM"):
		var count := 0
		for n in get_tree().get_nodes_in_group("quest_targets"):
			if n is Node and n.has_method("take_damage") and n.get("is_dead") != true:
				n.call("take_damage", 999.0, Vector3.UP)
				count += 1
		_toast("CHEAT: TARGETS CLEARED (%d)" % count)


func _toast(msg: String) -> void:
	_buffer = ""
	GameManager.show_toast(msg)


func _get_weapon_mount() -> Node:
	if GameManager.player == null:
		return null
	return GameManager.player.find_child("WeaponMount", true, false)


func _spawn_vehicle(label: String, path: String) -> void:
	if not ResourceLoader.exists(path):
		return
	var packed := load(path) as PackedScene
	if packed == null:
		return
	var actor: Node3D = GameManager.active_vehicle if GameManager.active_vehicle != null else GameManager.player
	var root := get_parent()
	if actor == null or root == null:
		return
	var fwd := -actor.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.01:
		fwd = Vector3(0, 0, 1)
	fwd = fwd.normalized()
	var spawn_pos := actor.global_position + fwd * 6.5 + Vector3(0, 2.2, 0)
	var car := packed.instantiate() as Node3D
	car.name = "%s_%d" % [label, Time.get_ticks_msec() % 10000]
	root.add_child(car)
	car.global_position = spawn_pos
	car.rotation.y = atan2(fwd.x, fwd.z)
	_toast("CHEAT: %s SPAWNED" % label)


func _set_rain(enabled: bool) -> void:
	var root := get_parent()
	if root == null:
		return
	var weather := root.get_node_or_null("WeatherEffects")
	if weather != null and weather.has_method("set_rain"):
		weather.call("set_rain", enabled)
	var kmap := root.get_node_or_null("Meridian")
	if kmap != null and kmap.has_method("set_wet"):
		kmap.call("set_wet", enabled)


func _set_dusk(enabled: bool) -> void:
	var root := get_parent()
	if root == null:
		return
	var kmap := root.get_node_or_null("Meridian")
	if kmap != null and kmap.has_method("set_dusk"):
		kmap.call("set_dusk", enabled)

extends Node3D

# Bridges Aurelia Bay's player, 8 vehicles, rigged NPCs, missions, and HUD onto
# the streamed real-world Kathmandu Valley map (scripts/ktm/kathmandu_map.gd).
# Press [F8] anytime to jump to the previous Aurelia Bay coastal boulevard backup.

const KTM_ORIGIN := Vector2(-686.3, 707.2)
const AMBIENT_MP3 := "res://assets/imported_ktm_world/audio/basantapur-square.mp3"

const VEHICLE_OFFSETS := [
	{"name": "LuxuryGT",      "off": Vector2(  0.0,  -4.5), "yaw": 180.0},
	{"name": "SupercarApex",  "off": Vector2(  4.5,  -4.5), "yaw": 180.0},
	{"name": "SportCoupe",    "off": Vector2( -4.5,  -4.5), "yaw": 180.0},
	{"name": "CoastalSUV",    "off": Vector2(  9.0,  -5.5), "yaw": 180.0},
	{"name": "CoastalPickup", "off": Vector2( -9.0,  -5.5), "yaw": 180.0},
	{"name": "VintageVan",    "off": Vector2( 13.5,  -6.5), "yaw": 180.0},
	{"name": "PoliceCruiser", "off": Vector2(-13.5,  -6.5), "yaw": 180.0},
	{"name": "YellowCab1",    "off": Vector2(  0.0,  -12.5), "yaw": 90.0},
]

@onready var ktm_map: Node3D = $"../KathmanduMap"
var _track_timer := 0.0


func _ready() -> void:
	call_deferred("_align_world")
	_start_ambient_audio()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F8:
		GameManager.is_paused = false
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/main/main_aurelia_backup.tscn")


func _height(x: float, z: float) -> float:
	if ktm_map != null and ktm_map.has_method("_height_at"):
		return float(ktm_map.call("_height_at", x, z))
	return 0.0


func _snap_surface_y(x: float, z: float) -> float:
	var th := _height(x, z)
	var space := get_world_3d().direct_space_state
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, th + 28.0, z), Vector3(x, th - 12.0, z), 1)
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and absf(hit.position.y - th) < 6.0:
			return hit.position.y
	return th


func _align_world() -> void:
	var root := get_parent()
	if root == null or ktm_map == null:
		return

	# 1. Ground Player right beside the parked Luxury GT on Kathmandu's starting road
	var player := root.get_node_or_null("Player") as Node3D
	if player != null:
		var px := KTM_ORIGIN.x
		var pz := KTM_ORIGIN.y + 1.5
		var py := _snap_surface_y(px, pz)
		player.global_position = Vector3(px, py + 0.65, pz)
		if "last_grounded_position" in player:
			player.set("last_grounded_position", player.global_position)

	# 2. Ground all 8 playable vehicles cleanly around the starting plaza/road
	for vdef in VEHICLE_OFFSETS:
		var car := root.get_node_or_null(vdef["name"]) as Node3D
		if car == null:
			continue
		var vx: float = KTM_ORIGIN.x + float(vdef["off"].x)
		var vz: float = KTM_ORIGIN.y + float(vdef["off"].y)
		var vy := _snap_surface_y(vx, vz)
		car.global_position = Vector3(vx, vy + 0.85, vz)
		car.rotation_degrees = Vector3(0.0, float(vdef["yaw"]), 0.0)
		if car is RigidBody3D:
			(car as RigidBody3D).linear_velocity = Vector3.ZERO
			(car as RigidBody3D).angular_velocity = Vector3.ZERO
		if "last_safe_pos" in car:
			car.set("last_safe_pos", car.global_position)
			car.set("last_safe_yaw", car.global_rotation.y)

	# 3. Relocate and ground NPCSpawner pedestrians, contact, and hostile targets
	var spawner := root.get_node_or_null("NPCSpawner")
	if spawner != null:
		for child in spawner.get_children():
			if not (child is Node3D):
				continue
			var n := child as Node3D
			var nx := KTM_ORIGIN.x + clampf(n.position.x * 0.65, -45.0, 45.0)
			var nz := KTM_ORIGIN.y + clampf(n.position.z * 0.65, -45.0, 45.0)
			var ny := _snap_surface_y(nx, nz)
			n.global_position = Vector3(nx, ny + 0.35, nz)
			var wps_raw: Variant = n.get("waypoints")
			if wps_raw is Array and not (wps_raw as Array).is_empty():
				var shifted: Array[Vector3] = []
				for wp in (wps_raw as Array):
					if wp is Vector3:
						var wx := KTM_ORIGIN.x + clampf(wp.x * 0.65, -45.0, 45.0)
						var wz := KTM_ORIGIN.y + clampf(wp.z * 0.65, -45.0, 45.0)
						shifted.append(Vector3(wx, _height(wx, wz) + 0.25, wz))
				n.set("waypoints", shifted)

	# 4. Relocate MissionManager checkpoints & contact across real Kathmandu streets
	var missions := root.get_node_or_null("MissionManager")
	if missions != null:
		var raw_cps: Array[Vector2] = [
			KTM_ORIGIN + Vector2(  0.0, -58.0),
			KTM_ORIGIN + Vector2(-62.0, -10.0),
			KTM_ORIGIN + Vector2(-24.0,  58.0),
			KTM_ORIGIN + Vector2( 58.0,  12.0),
		]
		var cps: Array[Vector3] = []
		for cp in raw_cps:
			cps.append(Vector3(cp.x, _height(cp.x, cp.y) + 0.25, cp.y))
		missions.set("checkpoints", cps)
		var contact := spawner.get_node_or_null("MissionContact") as Node3D if spawner != null else null
		if contact != null:
			missions.set("contact_pos", contact.global_position)

	# Enable damp reflective Kathmandu cobblestone sheen matching golden-hour street look
	var rmat: Variant = ktm_map.get("_road_mat")
	if rmat is ShaderMaterial:
		(rmat as ShaderMaterial).set_shader_parameter("wetness", 0.52)

	GameManager.show_toast("KATHMANDU • NPC+TRAFFIC • TYPE CHEATS (HESOYAM/SPAWNGT/RAIN)")


func _process(delta: float) -> void:
	_track_timer -= delta
	if _track_timer <= 0.0:
		_track_timer = 0.45
		var target: Node3D = GameManager.active_vehicle if GameManager.active_vehicle != null else GameManager.player
		if target != null and ktm_map != null and ktm_map.has_method("set_tracked"):
			ktm_map.call("set_tracked", target)


func _start_ambient_audio() -> void:
	if not ResourceLoader.exists(AMBIENT_MP3):
		return
	var stream := load(AMBIENT_MP3) as AudioStream
	if stream == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = -18.0
	p.autoplay = true
	add_child(p)

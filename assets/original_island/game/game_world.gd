extends Node3D
## Kestrel Reach: spawning, parachute, swimming, health, police, day cycle, saving.

const Missions := preload("res://assets/original_island/game/missions.gd")
const TrafficCar := preload("res://assets/original_island/game/traffic_car.gd")
const Scenery := preload("res://assets/original_island/game/scenery.gd")
const Culling := preload("res://assets/original_island/game/culling.gd")
const Craft := preload("res://assets/original_island/game/craft.gd")
const Radar := preload("res://assets/original_island/game/radar.gd")
const FullMap := preload("res://assets/original_island/game/full_map.gd")
const ModelFitScript := preload("res://scripts/systems/model_fit.gd")
const PEDESTRIAN := preload("res://scenes/npc/pedestrian.tscn")
const CIVILIANS := [
	preload("res://assets/characters/aurelia/bay_resident.glb"),
	preload("res://assets/characters/aurelia/bay_worker.glb"),
]
const SECURITY := preload("res://assets/characters/aurelia/private_security.glb")
const CARS := ["sport_coupe", "suv", "pickup", "vintage_van", "yellow_cab", "supercar_apex", "luxury_gt", "porsche_911"]
const SAVE_PATH := "user://kestrel_save.json"

var data: Dictionary
var parked: Array[Node3D] = []
var sky_material: ShaderMaterial
var ultra := false
var fast := false
var missions: Node
var stars := 0
var heat_timer := 0.0
var police: Array[Node3D] = []
var parachute_open := false
var swimming := false
var fall_speed := 0.0
var traffic_cars: Array[Node3D] = []
var canopy: Node3D
var stars_label: Label
var help_label: Label
var last_kills := 0

@onready var player: CharacterBody3D = $Player
@onready var sun: DirectionalLight3D = $Sun
@onready var env: Environment = $WorldEnvironment.environment

func _ready() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/original_island/kestrel_data.json"))
	process_physics_priority = 10
	GameManager.active_vehicle = null
	GameManager.has_active_objective = false
	GameManager.kills = 0
	GameManager.cash = 500
	GameManager.player_health = GameManager.player_max_health
	GameManager.current_time_hours = 10.0
	_paint_water()
	player.global_position = place("spawn")
	_dress_world()
	Scenery.build(self)
	_tune_performance()
	player.cam_node.far = 20000.0
	player.cam_node.near = 0.25
	_build_ui()
	_build_canopy()
	_spawn_parked_cars()
	_spawn_traffic()
	_spawn_craft()
	_build_safehouse()
	_spawn_pedestrians()
	var culling := Culling.new()
	culling.world = self
	add_child(culling)
	missions = Missions.new()
	missions.world = self
	add_child(missions)
	_load_game()
	missions.begin()

func v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func place(key: String) -> Vector3:
	return v3(data.places[key])

func actor() -> Node3D:
	return GameManager.active_vehicle if GameManager.active_vehicle != null else player

func ground_height(at: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, 600, at.z), Vector3(at.x, -60, at.z), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else 0.0

# ---------- setup ----------

func _paint_water() -> void:
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.05, 0.3, 0.33)
	water.metallic = 0.3
	water.roughness = 0.08
	water.cull_mode = BaseMaterial3D.CULL_DISABLED
	for mesh: MeshInstance3D in $Lake.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = water

func _tune_performance() -> void:
	# Ground, roads and trees receive shadows but do not cast them.
	for mesh: MeshInstance3D in $Land.find_children("*", "MeshInstance3D", true, false):
		var title := String(mesh.name)
		for flat: String in ["Terrain", "asphalt", "yellow", "white_", "sidewalk"]:
			if title.begins_with(flat):
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if title.begins_with("yellow") or title.begins_with("white_"):
			mesh.visibility_range_end = 1500.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 180.0
	sun.directional_shadow_blend_splits = true
	if not ultra:
		env.ssao_enabled = false
		env.glow_enabled = false
	get_viewport().scaling_3d_scale = minf(get_viewport().scaling_3d_scale, 1.0 if ultra else 0.75)

func _dress_world() -> void:
	var sky := Sky.new()
	sky_material = ShaderMaterial.new()
	sky_material.shader = load("res://assets/original_island/game/sky.gdshader")
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.72
	env.fog_density = 0.00007
	env.fog_light_color = Color(0.66, 0.77, 0.9)
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.05
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	var waves := NoiseTexture2D.new()
	waves.noise = noise
	waves.width = 512
	waves.height = 512
	waves.seamless = true
	waves.as_normal_map = true
	waves.bump_strength = 5.0
	var ocean := ShaderMaterial.new()
	ocean.shader = load("res://assets/original_island/game/ocean.gdshader")
	ocean.set_shader_parameter("waves", waves)
	$Ocean.material_override = ocean
	if "--ultra" in OS.get_cmdline_user_args():
		set_ultra(true)

func set_fast(on: bool) -> void:
	# speed over looks: no sun shadows, lower 3D resolution
	if on and ultra:
		set_ultra(false)
	fast = on
	sun.shadow_enabled = not on
	get_viewport().scaling_3d_scale = 0.6 if on else 0.75

func set_ultra(on: bool) -> void:
	if on and fast:
		set_fast(false)
	ultra = on
	env.ssao_enabled = on
	env.ssr_enabled = on
	env.glow_enabled = on
	get_viewport().scaling_3d_scale = 1.0 if on else 0.75
	get_viewport().msaa_3d = Viewport.MSAA_4X if on else Viewport.MSAA_DISABLED
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if on else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 450.0 if on else 180.0
	RenderingServer.directional_shadow_atlas_set_size(4096 if on else 2048, true)

func _build_ui() -> void:
	var hud: CanvasLayer = load("res://scenes/ui/hud.tscn").instantiate()
	var routes := hud.get_node("BottomLeft/VBox/Minimap/Routes")
	routes.set_script(Radar)
	routes.world = self
	add_child(hud)
	add_child(load("res://scenes/ui/pause_menu.tscn").instantiate())
	var layer := CanvasLayer.new()
	layer.layer = 3
	add_child(layer)
	stars_label = Label.new()
	stars_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	stars_label.position = Vector2(-70, 70)
	stars_label.add_theme_font_size_override("font_size", 30)
	stars_label.add_theme_color_override("font_color", Color(1, 0.82, 0.25))
	layer.add_child(stars_label)
	help_label = Label.new()
	help_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	help_label.position = Vector2(-300, -34)
	help_label.custom_minimum_size = Vector2(600, 0)
	help_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help_label.text = "F vehicle  •  M map  •  K air drop  •  SPACE parachute  •  F9 fast  •  F10 ultra  •  ESC pause"
	layer.add_child(help_label)
	var map := FullMap.new()
	map.world = self
	map.name = "FullMap"
	layer.add_child(map)

func _build_canopy() -> void:
	canopy = Node3D.new()
	var dome := SphereMesh.new()
	dome.radius = 2.4
	dome.height = 1.8
	dome.is_hemisphere = true
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.42, 0.1)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	dome.material = mat
	var top := MeshInstance3D.new()
	top.mesh = dome
	top.position.y = 4.2
	canopy.add_child(top)
	canopy.position.y = -1.1
	for x in [-1.8, 1.8]:
		var line := MeshInstance3D.new()
		var rope := CylinderMesh.new()
		rope.top_radius = 0.008
		rope.bottom_radius = 0.008
		rope.height = 3.2
		line.mesh = rope
		line.position = Vector3(x * 0.55, 2.8, 0)
		line.rotation.z = -x * 0.22
		canopy.add_child(line)
	canopy.visible = false
	player.add_child(canopy)

func spawn_car(kind: String, at: Vector3, yaw: float) -> VehicleBody3D:
	var car: VehicleBody3D = load("res://scenes/vehicles/%s.tscn" % kind).instantiate()
	car.position = at + Vector3.UP * 0.9
	car.rotation.y = yaw
	add_child(car)
	car.car_cam.far = 20000.0
	car.car_cam.near = 0.4
	return car

func road_pose(road: String, index: int, side: float) -> Array:
	var pts: Array = data.roads[road].points
	var a := v3(pts[index % pts.size()])
	var b := v3(pts[(index + 1) % pts.size()])
	var dir := (b - a).normalized()
	var right := dir.cross(Vector3.UP).normalized()
	return [a + right * side, atan2(dir.x, dir.z)]

func _spawn_parked_cars() -> void:
	var near_spawn := spawn_car("sport_coupe", place("spawn") + Vector3(7, -0.5, -2.5), PI * 0.5)
	near_spawn.name = "Coupe"
	var spots := [["airfield", -40, 0], ["docks", 0, 20], ["village", 0, 60], ["farm", 0, -95]]
	for i in spots.size():
		var at := place(spots[i][0]) + Vector3(spots[i][1], 0.3, spots[i][2])
		spawn_car(CARS[(i + 1) % CARS.size()], at, randf() * TAU)
	var count: int = data.roads.highway.points.size()
	for i in 6:
		var pose := road_pose("highway", i * count / 6 + 17, 9.5)
		spawn_car(CARS[(i + 3) % CARS.size()], pose[0], pose[1])
	# kerb-side cars along the city streets (scenery until you take one)
	var xs: Array = data.streets_x
	var zs: Array = data.streets_z
	for i in 44:
		var car := TrafficCar.new()
		car.world = self
		car.kind = CARS[i % CARS.size()]
		car.parked = true
		var x: float = xs[(i * 5) % xs.size()]
		var z: float = (zs[i % (zs.size() - 1)] + zs[i % (zs.size() - 1) + 1]) * 0.5 + (i % 3 - 1) * 14.0
		var side := 1.0 if i % 2 == 0 else -1.0
		car.position = Vector3(x + side * 4.6, place("city").y + 0.55, z)
		car.rotation.y = 0.0 if side < 0 else PI
		add_child(car)
		parked.append(car)

func _spawn_traffic() -> void:
	var count: int = data.roads.highway.points.size()
	for i in 14:
		var car := TrafficCar.new()
		car.world = self
		car.kind = CARS[i % CARS.size()]
		car.direction = 1 if i % 2 == 0 else -1
		car.index = float(i * count / 14 + 3)
		add_child(car)
		traffic_cars.append(car)

func _mount(npc: Node3D, scene: PackedScene, height: float) -> void:
	var model: Node3D = scene.instantiate()
	npc.get_node("VisualRoot").add_child(model)
	ModelFitScript.fit_by_height(model, height, 0.0)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.visibility_range_end = 70.0
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func spawn_person(at: Vector3, route: Array[Vector3], hostile := false) -> CharacterBody3D:
	var npc: CharacterBody3D = PEDESTRIAN.instantiate()
	npc.waypoints = route
	npc.walk_speed = randf_range(1.3, 1.9)
	if hostile:
		npc.is_static_contact = true
		npc.is_hostile_target = true
		npc.max_hp = 80.0
	npc.position = at
	_mount(npc, SECURITY if hostile else CIVILIANS[randi() % 2], 1.76)
	add_child(npc)
	return npc

func _spawn_pedestrians() -> void:
	var xs: Array = data.streets_x
	var zs: Array = data.streets_z
	var y: float = place("city").y + 0.5
	for i in 36:
		var x: float = xs[(i * 3) % (xs.size() - 1)] + 8.2
		var z: float = zs[i % (zs.size() - 1)]
		var z2: float = zs[i % (zs.size() - 1) + 1]
		var route: Array[Vector3] = [Vector3(x, y, z - 11.0), Vector3(x, y, z2 + 11.0)]
		spawn_person(route[i % 2], route)

func _spawn_craft() -> void:
	_add_craft("plane", "Plane", place("plane"), PI * 0.5)
	_add_craft("boat", "Boat", place("boat"), 0.0)

func _add_craft(type: String, title: String, at: Vector3, yaw: float) -> void:
	var craft := Craft.new()
	craft.world = self
	craft.kind = type
	craft.name = title
	craft.position = at
	craft.rotation.y = yaw
	craft.set_meta("home", Transform3D(Basis(Vector3.UP, yaw), at))
	add_child(craft)

func _build_safehouse() -> void:
	var house := Node3D.new()
	house.name = "Safehouse"
	house.position = place("safehouse")
	house.rotation.y = PI
	add_child(house)
	var wall := Color(0.82, 0.74, 0.6)
	# [size, position, colour]; the doorway in the front wall faces the highway
	for piece: Array in [
		[Vector3(10, 0.3, 8), Vector3(0, 0, 0), Color(0.45, 0.3, 0.2)],
		[Vector3(10, 0.3, 8), Vector3(0, 3.6, 0), Color(0.5, 0.2, 0.15)],
		[Vector3(10, 3.6, 0.3), Vector3(0, 1.8, 4), wall],
		[Vector3(0.3, 3.6, 8), Vector3(-5, 1.8, 0), wall],
		[Vector3(0.3, 3.6, 8), Vector3(5, 1.8, 0), wall],
		[Vector3(3.9, 3.6, 0.3), Vector3(-3.05, 1.8, -4), wall],
		[Vector3(3.9, 3.6, 0.3), Vector3(3.05, 1.8, -4), wall],
		[Vector3(2.2, 0.6, 3), Vector3(-3.4, 0.45, 2.2), Color(0.2, 0.3, 0.55)],
		[Vector3(2.0, 0.9, 1.0), Vector3(3.4, 0.6, 3.2), Color(0.35, 0.22, 0.12)],
		[Vector3(2.6, 0.8, 1.0), Vector3(3.0, 0.55, -0.5), Color(0.3, 0.4, 0.3)]]:
		var body := StaticBody3D.new()
		body.position = piece[1]
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = piece[0]
		shape.shape = box
		body.add_child(shape)
		var mesh := BoxMesh.new()
		mesh.size = piece[0]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = piece[2]
		mesh.material = mat
		var visual := MeshInstance3D.new()
		visual.mesh = mesh
		body.add_child(visual)
		house.add_child(body)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 3.0, 0)
	lamp.omni_range = 9.0
	lamp.light_color = Color(1, 0.85, 0.6)
	house.add_child(lamp)
	var rest := Area3D.new()
	rest.collision_mask = 2
	var zone := CollisionShape3D.new()
	var zone_box := BoxShape3D.new()
	zone_box.size = Vector3(8, 3, 6)
	zone.shape = zone_box
	zone.position.y = 1.6
	rest.add_child(zone)
	rest.body_entered.connect(_on_safehouse_entered)
	house.add_child(rest)

func _on_safehouse_entered(body: Node3D) -> void:
	if body != player or missions == null:
		return
	GameManager.set_health(GameManager.player_max_health)
	save_game()
	GameManager.show_toast("SAFEHOUSE - rested and saved")

# ---------- police ----------

func add_stars(amount: int) -> void:
	stars = clampi(stars + amount, 0, 5)
	heat_timer = 0.0
	_refresh_stars()
	missions.on_wanted(stars)

func clear_stars() -> void:
	stars = 0
	for car in police:
		car.queue_free()
	police.clear()
	_refresh_stars()

func _refresh_stars() -> void:
	stars_label.text = "" if stars == 0 else "WANTED " + "★".repeat(stars)

func _update_police(delta: float) -> void:
	if GameManager.kills > last_kills:
		last_kills = GameManager.kills
		if not missions.kills_are_sanctioned():
			add_stars(1)
	if stars == 0:
		return
	var target := actor().global_position
	while police.size() < stars:
		var car := TrafficCar.new()
		car.world = self
		car.kind = "police_cruiser"
		car.chasing = true
		var angle := randf() * TAU
		var at := target + Vector3(cos(angle), 0, sin(angle)) * 90.0
		at.y = maxf(ground_height(at), 0.5)
		car.position = at
		add_child(car)
		police.append(car)
	var nearest := 1e9
	for car in police:
		nearest = minf(nearest, car.global_position.distance_to(target))
	if nearest < 9.0:
		damage((4.0 if GameManager.active_vehicle != null else 9.0) * delta * police.size())
	# escape by keeping every cruiser far away
	heat_timer = heat_timer + delta if nearest > 70.0 else 0.0
	if heat_timer > 8.0:
		clear_stars()
		GameManager.show_toast("YOU LOST THEM")
		missions.on_wanted(0)

# ---------- player ----------

func damage(amount: float) -> void:
	GameManager.set_health(GameManager.player_health - amount)
	if GameManager.player_health <= 0.0:
		respawn()

func respawn() -> void:
	if GameManager.active_vehicle != null:
		GameManager.active_vehicle.exit_vehicle()
	player.global_position = place("spawn")
	player.velocity = Vector3.ZERO
	fall_speed = 0.0
	clear_stars()
	GameManager.set_health(GameManager.player_max_health)
	GameManager.cash = maxi(0, GameManager.cash - 100)
	GameManager.add_cash(0)
	GameManager.show_toast("YOU WERE DOWNED  -$100")

func air_drop(over: Vector3, height := 650.0) -> void:
	if GameManager.active_vehicle != null:
		return
	player.global_position = Vector3(over.x, height, over.z)
	player.velocity = Vector3.ZERO

func _update_player(delta: float) -> void:
	if GameManager.active_vehicle != null:
		parachute_open = false
		canopy.visible = false
		fall_speed = 0.0
		return
	var at := player.global_position
	var lake: Dictionary = data.lake
	var in_lake: bool = pow((at.x - lake.x) / lake.rx, 2) + pow((at.z - lake.z) / lake.rz, 2) < 1.0
	var level: float = lake.y if in_lake else 0.0
	swimming = at.y < level - 0.9
	if swimming:
		# float with the head above water; SPACE gives a small hop to climb out
		player.velocity.y = clampf((level - 1.0 - at.y) * 3.0, -2.0, 4.0)
		if Input.is_action_pressed("jump") and at.y > level - 1.6:
			player.velocity.y = 6.0
		player.velocity.x *= 0.9
		player.velocity.z *= 0.9
		parachute_open = false
		fall_speed = 0.0
	elif player.is_on_floor():
		if fall_speed > 16.0:
			damage((fall_speed - 16.0) * 4.0)
		if parachute_open:
			missions.on_parachute_landing(at)
		parachute_open = false
		fall_speed = 0.0
	else:
		if Input.is_action_just_pressed("jump") and player.velocity.y < -8.0 and not parachute_open:
			open_parachute()
		var limit := 6.0 if parachute_open else 52.0
		player.velocity.y = maxf(player.velocity.y, -limit)
		if parachute_open:
			var input := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
			var basis: Basis = player.camera_pivot.global_transform.basis
			var wish := basis.x * input.x + basis.z * input.y
			player.velocity.x = move_toward(player.velocity.x, wish.x * 16.0, 20.0 * delta)
			player.velocity.z = move_toward(player.velocity.z, wish.z * 16.0, 20.0 * delta)
		fall_speed = -player.velocity.y
	canopy.visible = parachute_open

func open_parachute() -> void:
	parachute_open = true
	GameManager.show_toast("PARACHUTE OPEN")

# ---------- loop ----------

func _physics_process(delta: float) -> void:
	_update_player(delta)
	_update_police(delta)
	_update_sky(delta)

func _update_sky(delta: float) -> void:
	GameManager.current_time_hours = fmod(GameManager.current_time_hours + delta / 60.0, 24.0)
	var day := clampf(sin((GameManager.current_time_hours - 6.0) / 12.0 * PI), 0.0, 1.0)
	var light := smoothstep(0.0, 0.35, day)
	sun.rotation = Vector3(-deg_to_rad(12.0 + day * 55.0), (GameManager.current_time_hours - 12.0) * 0.2, 0)
	sun.light_energy = 0.08 + 1.05 * light
	sun.light_color = Color(1.0, 0.62, 0.38).lerp(Color(1.0, 0.95, 0.86), day)
	sky_material.set_shader_parameter("day", light)
	env.background_energy_multiplier = 1.0
	env.ambient_light_energy = 0.3 + 0.5 * light

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo) or GameManager.is_paused:
		return
	if event.physical_keycode == KEY_F9:
		set_fast(not fast)
		GameManager.show_toast("FAST MODE " + ("ON" if fast else "OFF"))
	elif event.physical_keycode == KEY_F10:
		set_ultra(not ultra)
		GameManager.show_toast("ULTRA GRAPHICS " + ("ON" if ultra else "OFF"))
	elif event.physical_keycode == KEY_K:
		air_drop(player.global_position)
	elif event.physical_keycode == KEY_F and GameManager.active_vehicle == null:
		for car in traffic_cars + parked:
			if car.global_position.distance_to(player.global_position) < 5.0:
				carjack(car)
				get_viewport().set_input_as_handled()
				return

func carjack(car: Node3D) -> void:
	var mine := spawn_car(car.kind, car.global_position, car.rotation.y)
	traffic_cars.erase(car)
	parked.erase(car)
	car.queue_free()
	mine.enter_vehicle(player)
	add_stars(1)

# ---------- saving ----------

func save_game() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify({"cash": GameManager.cash, "mission": missions.index, "found": missions.found}))

func _load_game() -> void:
	if "--fresh" in OS.get_cmdline_user_args() or not FileAccess.file_exists(SAVE_PATH):
		return
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if saved is Dictionary:
		GameManager.cash = int(saved.get("cash", 500))
		missions.index = int(saved.get("mission", 0))
		for id in saved.get("found", []):
			missions.found.append(int(id))

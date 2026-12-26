extends Node

signal pause_changed(is_paused: bool)
signal interaction_prompt_changed(text: String)
signal mission_changed(title: String, subtitle: String, distance_text: String)
signal mission_toast(text: String)
signal health_changed(current: float, maximum: float)
signal cash_changed(amount: int)
signal kills_changed(count: int)
signal vehicle_state_changed(active: bool, speed_kmh: float, gear: String, nitro: float)
signal weapon_state_changed(weapon_name: String, mag_ammo: int, reserve_ammo: int, active: bool)
signal crosshair_target_changed(on_enemy: bool)

const CHIME_SFX_PATH := "res://assets/audio/ktm/chime.wav"

var is_paused: bool = false
var chime_audio: AudioStreamPlayer = null

func _ready() -> void:
	if ResourceLoader.exists(CHIME_SFX_PATH):
		chime_audio = AudioStreamPlayer.new()
		chime_audio.stream = load(CHIME_SFX_PATH) as AudioStream
		chime_audio.volume_db = -12.0
		add_child(chime_audio)
var current_time_hours: float = 15.20
var player_health: float = 100.0
var player_max_health: float = 100.0
var cash: int = 3800
var kills: int = 0
var current_mission_title: String = "FIRST RIDE"
var current_mission_subtitle: String = "Enter the Apex GT Supercar [F]"
var current_mission_distance: String = ""
var player: Node3D = null
var active_vehicle: Node3D = null
var active_objective_pos: Vector3 = Vector3.ZERO
var has_active_objective: bool = false

func set_paused(paused: bool) -> void:
	is_paused = paused
	get_tree().paused = paused
	if paused:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	pause_changed.emit(is_paused)

func start_game() -> void:
	active_vehicle = null
	player = null
	has_active_objective = false
	cash = 3800
	kills = 0
	player_health = player_max_health
	is_paused = false
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main/main.tscn")

func return_to_main_menu() -> void:
	is_paused = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")

func set_interaction_prompt(text: String) -> void:
	interaction_prompt_changed.emit(text)

func set_mission(title: String, subtitle: String, dist_text: String = "") -> void:
	current_mission_title = title
	current_mission_subtitle = subtitle
	current_mission_distance = dist_text
	mission_changed.emit(title, subtitle, dist_text)

func show_toast(text: String) -> void:
	if chime_audio != null and not is_paused:
		chime_audio.play()
	mission_toast.emit(text)

func add_cash(amount: int) -> void:
	cash += amount
	cash_changed.emit(cash)

func add_kill() -> void:
	kills += 1
	kills_changed.emit(kills)

func set_health(value: float) -> void:
	player_health = clampf(value, 0.0, player_max_health)
	health_changed.emit(player_health, player_max_health)

func emit_vehicle_state(active: bool, speed_kmh: float, gear: String, nitro: float) -> void:
	vehicle_state_changed.emit(active, speed_kmh, gear, nitro)

func emit_weapon_state(weapon_name: String, mag_ammo: int, reserve_ammo: int, active: bool) -> void:
	weapon_state_changed.emit(weapon_name, mag_ammo, reserve_ammo, active)

func emit_crosshair_target(on_enemy: bool) -> void:
	crosshair_target_changed.emit(on_enemy)

func get_formatted_time() -> String:
	var h := int(floor(current_time_hours)) % 24
	var m := int(floor((current_time_hours - floor(current_time_hours)) * 60.0))
	return "%02d:%02d" % [h, m]

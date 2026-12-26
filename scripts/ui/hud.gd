extends CanvasLayer

@onready var fps_label: Label = $TopRight/Panel/VBox/FpsLabel
@onready var time_label: Label = $TopRight/Panel/VBox/TimeRow/TimeLabel
@onready var cash_label: Label = $TopRight/Panel/VBox/TimeRow/CashLabel
@onready var kills_label: Label = $TopRight/Panel/VBox/KillsLabel
@onready var mission_title: Label = $TopLeft/MissionBox/HBox/VBox/Title
@onready var mission_sub: Label = $TopLeft/MissionBox/HBox/VBox/Subtitle
@onready var mission_dist: Label = $TopLeft/MissionBox/HBox/DistBadge/DistLabel
@onready var dist_badge: PanelContainer = $TopLeft/MissionBox/HBox/DistBadge
@onready var health_bar: ProgressBar = $BottomLeft/VBox/HealthBar
@onready var prompt_panel: PanelContainer = $BottomCenter/PromptPanel
@onready var prompt_label: Label = $BottomCenter/PromptPanel/PromptLabel
@onready var toast_panel: PanelContainer = $TopCenter/ToastPanel
@onready var toast_label: Label = $TopCenter/ToastPanel/ToastLabel
@onready var player_dot: ColorRect = $BottomLeft/VBox/Minimap/PlayerDot
@onready var obj_dot: ColorRect = $BottomLeft/VBox/Minimap/ObjectiveDot
@onready var car_dot: ColorRect = $BottomLeft/VBox/Minimap/CarDot

@onready var speedo_panel: PanelContainer = $BottomRight/SpeedoPanel
@onready var speed_value: Label = $BottomRight/SpeedoPanel/VBox/TopRow/SpeedValue
@onready var gear_label: Label = $BottomRight/SpeedoPanel/VBox/TopRow/GearBox/GearLabel
@onready var nitro_bar: ProgressBar = $BottomRight/SpeedoPanel/VBox/NitroBar

@onready var weapon_panel: PanelContainer = $BottomRight/WeaponPanel
@onready var weapon_name_label: Label = $BottomRight/WeaponPanel/VBox/WeaponName
@onready var ammo_label: Label = $BottomRight/WeaponPanel/VBox/AmmoLabel
@onready var crosshair: Label = $Crosshair

var toast_timer: float = 0.0

func _ready() -> void:
	GameManager.interaction_prompt_changed.connect(_on_prompt_changed)
	GameManager.mission_changed.connect(_on_mission_changed)
	GameManager.mission_toast.connect(_on_toast)
	GameManager.health_changed.connect(_on_health_changed)
	GameManager.cash_changed.connect(_on_cash_changed)
	GameManager.kills_changed.connect(_on_kills_changed)
	GameManager.vehicle_state_changed.connect(_on_vehicle_state)
	GameManager.weapon_state_changed.connect(_on_weapon_state)
	GameManager.crosshair_target_changed.connect(_on_crosshair_target)

	prompt_panel.visible = false
	toast_panel.visible = false
	speedo_panel.visible = false
	weapon_panel.visible = true
	mission_title.text = GameManager.current_mission_title
	mission_sub.text = GameManager.current_mission_subtitle
	_set_dist_badge(GameManager.current_mission_distance)
	cash_label.text = "$%s" % _fmt_cash(GameManager.cash)
	kills_label.text = "KO: %d" % GameManager.kills
	health_bar.max_value = GameManager.player_max_health
	health_bar.value = GameManager.player_health

func _fmt_cash(val: int) -> String:
	var s := str(val)
	if s.length() > 3:
		return s.insert(s.length() - 3, ",")
	return s

func _world_to_map(p: Vector3) -> Vector2:
	var actor: Node3D = GameManager.active_vehicle if GameManager.active_vehicle != null else GameManager.player
	var center := actor.global_position if actor != null else Vector3.ZERO
	var nx := clampf(0.5 + (p.x - center.x) / 260.0, 0.05, 0.95)
	var nz := clampf(0.5 + (p.z - center.z) / 260.0, 0.05, 0.95)
	return Vector2(nx * 176.0 - 4.0, nz * 124.0 - 4.0)

func _process(delta: float) -> void:
	fps_label.visible = SettingsManager.show_fps
	if SettingsManager.show_fps:
		var fps := Engine.get_frames_per_second()
		var mem_mb := Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0)
		fps_label.text = "%d FPS  •  %.0f MB" % [fps, mem_mb]
	time_label.text = GameManager.get_formatted_time()

	if toast_timer > 0.0:
		toast_timer -= delta
		if toast_timer <= 0.0:
			toast_panel.visible = false

	var actor: Node3D = GameManager.active_vehicle if GameManager.active_vehicle != null else GameManager.player
	if actor != null:
		player_dot.position = _world_to_map(actor.global_position)

	var car := get_tree().get_first_node_in_group("vehicles") as Node3D
	if car != null and GameManager.active_vehicle == null:
		car_dot.visible = true
		car_dot.position = _world_to_map(car.global_position)
	else:
		car_dot.visible = false

	obj_dot.visible = GameManager.has_active_objective
	if GameManager.has_active_objective:
		obj_dot.position = _world_to_map(GameManager.active_objective_pos)

func _on_prompt_changed(text: String) -> void:
	prompt_panel.visible = text != ""
	prompt_label.text = text

func _set_dist_badge(d: String) -> void:
	dist_badge.visible = d != ""
	mission_dist.text = d

func _on_mission_changed(title: String, subtitle: String, dist_text: String) -> void:
	mission_title.text = title
	mission_sub.text = subtitle
	_set_dist_badge(dist_text)

func _on_toast(text: String) -> void:
	toast_label.text = text
	toast_panel.visible = true
	toast_timer = 3.2

func _on_cash_changed(amount: int) -> void:
	cash_label.text = "$%s" % _fmt_cash(amount)

func _on_kills_changed(count: int) -> void:
	kills_label.text = "KO: %d" % count

func _on_health_changed(current: float, maximum: float) -> void:
	health_bar.max_value = maximum
	health_bar.value = current

func _on_vehicle_state(active: bool, speed_kmh: float, gear: String, nitro: float) -> void:
	speedo_panel.visible = active
	if active:
		weapon_panel.visible = false
		crosshair.visible = false
		speed_value.text = "%03d" % int(round(speed_kmh))
		gear_label.text = gear
		nitro_bar.value = nitro

func _on_weapon_state(w_name: String, mag: int, res: int, active: bool) -> void:
	if GameManager.active_vehicle != null:
		weapon_panel.visible = false
		crosshair.visible = false
		return
	weapon_panel.visible = true
	crosshair.visible = active
	weapon_name_label.text = w_name
	ammo_label.text = ("%d / %d" % [mag, res]) if active else "1:OFF 2:9MM 3:AK 4:SG 5:SMG 6:RPG"

func _on_crosshair_target(on_enemy: bool) -> void:
	crosshair.modulate = Color(1.0, 0.2, 0.22, 1.0) if on_enemy else Color(0.96, 0.98, 1.0, 0.9)

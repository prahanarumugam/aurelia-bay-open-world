extends Control

@onready var main_panel: VBoxContainer = $CenterPanel/MenuButtons
@onready var graphics_panel: PanelContainer = $GraphicsOverlay
@onready var controls_panel: PanelContainer = $ControlsOverlay
@onready var preset_btn: Button = $GraphicsOverlay/VBox/PresetRow/PresetButton
@onready var res_btn: Button = $GraphicsOverlay/VBox/ResRow/ResButton
@onready var fps_btn: Button = $GraphicsOverlay/VBox/FpsRow/FpsButton
@onready var show_fps_check: CheckButton = $GraphicsOverlay/VBox/ShowFpsCheck
@onready var sens_slider: HSlider = $ControlsOverlay/VBox/SensRow/SensSlider
@onready var sens_value: Label = $ControlsOverlay/VBox/SensRow/SensValue

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	graphics_panel.visible = false
	controls_panel.visible = false
	_refresh_labels()

func _refresh_labels() -> void:
	preset_btn.text = SettingsManager.get_preset_name()
	var res: Vector2i = SettingsManager.RESOLUTIONS[clampi(SettingsManager.resolution_index, 0, SettingsManager.RESOLUTIONS.size() - 1)]
	res_btn.text = "%dx%d" % [res.x, res.y]
	fps_btn.text = "UNCAPPED" if SettingsManager.target_fps == 0 else "%d FPS" % SettingsManager.target_fps
	show_fps_check.button_pressed = SettingsManager.show_fps
	sens_slider.value = SettingsManager.mouse_sensitivity * 1000.0
	sens_value.text = "%.1f" % sens_slider.value

func _on_play_pressed() -> void:
	GameManager.start_game()

func _on_world_inspector_pressed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/world/world_inspector.tscn")

func _on_graphics_pressed() -> void:
	graphics_panel.visible = true
	controls_panel.visible = false
	_refresh_labels()

func _on_controls_pressed() -> void:
	controls_panel.visible = true
	graphics_panel.visible = false
	_refresh_labels()

func _on_settings_pressed() -> void:
	_on_graphics_pressed()

func _on_exit_pressed() -> void:
	get_tree().quit()

func _on_preset_cycle() -> void:
	SettingsManager.graphics_preset = (SettingsManager.graphics_preset + 1) % 3
	SettingsManager.apply_all()
	SettingsManager.save_settings()
	_refresh_labels()

func _on_res_cycle() -> void:
	SettingsManager.resolution_index = (SettingsManager.resolution_index + 1) % SettingsManager.RESOLUTIONS.size()
	SettingsManager.apply_all()
	SettingsManager.save_settings()
	_refresh_labels()

func _on_fps_cycle() -> void:
	if SettingsManager.target_fps == 30:
		SettingsManager.target_fps = 60
	elif SettingsManager.target_fps == 60:
		SettingsManager.target_fps = 0
	else:
		SettingsManager.target_fps = 30
	SettingsManager.apply_all()
	SettingsManager.save_settings()
	_refresh_labels()

func _on_show_fps_toggled(toggled_on: bool) -> void:
	SettingsManager.show_fps = toggled_on
	SettingsManager.save_settings()

func _on_sens_changed(value: float) -> void:
	SettingsManager.mouse_sensitivity = value / 1000.0
	sens_value.text = "%.1f" % value
	SettingsManager.save_settings()

func _on_close_overlay() -> void:
	graphics_panel.visible = false
	controls_panel.visible = false

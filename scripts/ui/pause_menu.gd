extends CanvasLayer

@onready var root_control: Control = $Backdrop
@onready var preset_btn: Button = $Backdrop/Panel/VBox/PresetRow/PresetButton
@onready var fps_btn: Button = $Backdrop/Panel/VBox/FpsRow/FpsButton

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root_control.visible = false
	_refresh()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		var next_state := not GameManager.is_paused
		GameManager.set_paused(next_state)
		root_control.visible = next_state
		if next_state:
			_refresh()

func _refresh() -> void:
	preset_btn.text = SettingsManager.get_preset_name()
	fps_btn.text = "UNCAPPED" if SettingsManager.target_fps == 0 else "%d FPS" % SettingsManager.target_fps

func _on_resume_pressed() -> void:
	GameManager.set_paused(false)
	root_control.visible = false

func _on_preset_pressed() -> void:
	SettingsManager.graphics_preset = (SettingsManager.graphics_preset + 1) % 3
	SettingsManager.apply_all()
	SettingsManager.save_settings()
	_refresh()

func _on_fps_pressed() -> void:
	if SettingsManager.target_fps == 30:
		SettingsManager.target_fps = 60
	elif SettingsManager.target_fps == 60:
		SettingsManager.target_fps = 0
	else:
		SettingsManager.target_fps = 30
	SettingsManager.apply_all()
	SettingsManager.save_settings()
	_refresh()

func _on_menu_pressed() -> void:
	GameManager.return_to_main_menu()

func _on_exit_pressed() -> void:
	get_tree().quit()

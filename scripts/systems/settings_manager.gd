extends Node

signal settings_changed

enum GraphicsPreset { LOW, MEDIUM, HIGH }

const SAVE_PATH := "user://settings.cfg"

const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
]

var graphics_preset: int = GraphicsPreset.HIGH
var resolution_index: int = 0
var target_fps: int = 30
var mouse_sensitivity: float = 0.0028
var show_fps: bool = true
var fullscreen: bool = false

func _ready() -> void:
	load_settings()
	if "--high" in OS.get_cmdline_user_args():
		graphics_preset = GraphicsPreset.HIGH
		resolution_index = 0
	apply_all()

func apply_all() -> void:
	Engine.max_fps = target_fps
	_apply_resolution()
	_apply_graphics_preset()
	settings_changed.emit()

func _apply_resolution() -> void:
	var win := get_window()
	if win == null:
		return
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		var res: Vector2i = RESOLUTIONS[clampi(resolution_index, 0, RESOLUTIONS.size() - 1)]
		DisplayServer.window_set_size(res)

func _apply_graphics_preset() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	match graphics_preset:
		GraphicsPreset.LOW:
			vp.scaling_3d_scale = 0.68
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
			RenderingServer.directional_shadow_atlas_set_size(1024, true)
		GraphicsPreset.MEDIUM:
			vp.scaling_3d_scale = 0.88
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			RenderingServer.directional_shadow_atlas_set_size(1024, true)
		GraphicsPreset.HIGH:
			vp.scaling_3d_scale = 1.0
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			RenderingServer.directional_shadow_atlas_set_size(2048, true)

func get_preset_name(preset: int = -1) -> String:
	var p := graphics_preset if preset == -1 else preset
	match p:
		GraphicsPreset.LOW: return "LOW"
		GraphicsPreset.MEDIUM: return "MEDIUM"
		GraphicsPreset.HIGH: return "HIGH"
	return "MEDIUM"

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("graphics", "preset", graphics_preset)
	cfg.set_value("graphics", "resolution_index", resolution_index)
	cfg.set_value("graphics", "target_fps", target_fps)
	cfg.set_value("graphics", "fullscreen", fullscreen)
	cfg.set_value("graphics", "show_fps", show_fps)
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.save(SAVE_PATH)

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	graphics_preset = cfg.get_value("graphics", "preset", graphics_preset)
	resolution_index = cfg.get_value("graphics", "resolution_index", resolution_index)
	target_fps = cfg.get_value("graphics", "target_fps", target_fps)
	fullscreen = cfg.get_value("graphics", "fullscreen", fullscreen)
	show_fps = cfg.get_value("graphics", "show_fps", show_fps)
	mouse_sensitivity = cfg.get_value("controls", "mouse_sensitivity", mouse_sensitivity)

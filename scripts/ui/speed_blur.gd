extends ColorRect

# Drives speed_blur.gdshader from GameManager.active_vehicle speed (disabled on LOW).

const BLUR_SHADER := preload("res://shaders/speed_blur.gdshader")
@export var blur_start_kmh := 58.0
@export var blur_max_kmh := 175.0
@export var max_blur := 0.52

var _mat: ShaderMaterial


func _ready() -> void:
	name = "SpeedBlur"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = BLUR_SHADER
	material = _mat
	visible = false


func _process(_delta: float) -> void:
	if SettingsManager.graphics_preset == SettingsManager.GraphicsPreset.LOW:
		visible = false
		return
	var car := GameManager.active_vehicle
	if car == null or not (car is RigidBody3D):
		visible = false
		return
	var kmh: float = (car as RigidBody3D).linear_velocity.length() * 3.6
	var t := clampf((kmh - blur_start_kmh) / maxf(blur_max_kmh - blur_start_kmh, 0.01), 0.0, 1.0)
	visible = t > 0.01
	if visible:
		_mat.set_shader_parameter("amount", t * max_blur)

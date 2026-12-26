extends Node3D

@export var min_pitch_deg: float = -45.0
@export var max_pitch_deg: float = 55.0
@export var min_distance: float = 2.8
@export var max_distance: float = 9.0
@export var zoom_step: float = 0.65
@export var default_distance: float = 3.45

@onready var spring_arm: SpringArm3D = $SpringArm3D
@onready var camera: Camera3D = $SpringArm3D/Camera3D

var yaw: float = 0.0
var pitch: float = -0.19
var capture_delay := 0.4
var first_person := false
var target_distance: float

func _ready() -> void:
	target_distance = default_distance
	spring_arm.spring_length = target_distance
	spring_arm.add_excluded_object(get_parent().get_rid())
	rotation = Vector3(pitch, yaw, 0.0)

func _unhandled_input(event: InputEvent) -> void:
	if GameManager.is_paused:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_V:
		first_person = not first_person
		get_node("../VisualRoot").visible = not first_person
		spring_arm.position.x = 0.0 if first_person else 0.42
		spring_arm.spring_length = 0.0 if first_person else target_distance
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens := SettingsManager.mouse_sensitivity
		if capture_delay > 0.0: return
		yaw -= event.relative.x * sens
		pitch -= event.relative.y * sens
		pitch = clampf(pitch, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
		rotation = Vector3(pitch, yaw, 0.0)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			target_distance = clampf(target_distance - zoom_step, min_distance, max_distance)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			target_distance = clampf(target_distance + zoom_step, min_distance, max_distance)
		elif event.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _process(delta: float) -> void:
	capture_delay -= delta
	if first_person: return
	spring_arm.spring_length = lerpf(spring_arm.spring_length, target_distance, 10.0 * delta)

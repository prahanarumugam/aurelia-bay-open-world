extends Camera3D

@export var base_speed: float = 120.0
@export var boost_speed: float = 550.0
@export var mouse_sensitivity: float = 0.0025

var yaw: float = 0.0
var pitch: float = -0.32

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	rotation = Vector3(pitch, yaw, 0.0)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * mouse_sensitivity
		pitch = clampf(pitch - event.relative.y * mouse_sensitivity, deg_to_rad(-88.0), deg_to_rad(88.0))
		rotation = Vector3(pitch, yaw, 0.0)
	elif event is InputEventKey and event.pressed:
		match event.physical_keycode:
			KEY_TAB:
				Input.mouse_mode = (
					Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
					else Input.MOUSE_MODE_CAPTURED
				)
			KEY_ESCAPE:
				get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
			KEY_1: _tp(Vector3(0, 220, 400))       # Downtown Skyscrapers
			KEY_2: _tp(Vector3(-4200, 180, 1200))  # International Airport
			KEY_3: _tp(Vector3(-3900, 160, 3800))  # Harbour & Port
			KEY_4: _tp(Vector3(0, 160, 4500))      # Coastal Beaches
			KEY_5: _tp(Vector3(-400, 680, -5600))  # Northern Mountains
			KEY_6: _tp(Vector3(4400, 240, -2800))  # Desert Mesas
			KEY_7: _tp(Vector3(1200, 210, -2600))  # Lake & River
			KEY_8: _tp(Vector3(-3800, 280, -2600)) # Luxury Hills

func _tp(pos: Vector3) -> void:
	global_position = pos

func _process(delta: float) -> void:
	var spd := boost_speed if Input.is_key_pressed(KEY_SHIFT) else base_speed
	var dir := Vector3.ZERO
	if Input.is_key_pressed(KEY_W): dir -= global_transform.basis.z
	if Input.is_key_pressed(KEY_S): dir += global_transform.basis.z
	if Input.is_key_pressed(KEY_A): dir -= global_transform.basis.x
	if Input.is_key_pressed(KEY_D): dir += global_transform.basis.x
	if Input.is_key_pressed(KEY_SPACE): dir += Vector3.UP
	if Input.is_key_pressed(KEY_CTRL): dir -= Vector3.UP
	if dir.length_squared() > 0.001:
		global_position += dir.normalized() * spd * delta
		global_position.x = clampf(global_position.x, -8200.0, 8200.0)
		global_position.z = clampf(global_position.z, -8200.0, 8200.0)
		global_position.y = maxf(global_position.y, 4.0)

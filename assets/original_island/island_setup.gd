extends Node3D
## Lake material, long view distance, and a skydive start on the K key.

const SKYDIVE_POINT := Vector3(-250.0, 700.0, 1150.0)
const MAX_FALL_SPEED := 55.0

func _ready() -> void:
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.05, 0.3, 0.33)
	water.metallic = 0.3
	water.roughness = 0.08
	water.cull_mode = BaseMaterial3D.CULL_DISABLED
	for mesh: MeshInstance3D in $Lake.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = water
	$Player.cam_node.far = 20000.0

func _physics_process(_delta: float) -> void:
	$Player.velocity.y = maxf($Player.velocity.y, -MAX_FALL_SPEED)

func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and event.keycode == KEY_K:
		$Player.global_position = SKYDIVE_POINT
		$Player.velocity = Vector3.ZERO

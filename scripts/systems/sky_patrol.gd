extends Node3D

const ModelFitScript := preload("res://scripts/systems/model_fit.gd")

@export var orbit_radius: float = 95.0
@export var orbit_speed: float = 0.16
@export var altitude: float = 52.0
@export var target_size: float = 16.0
@export var model_path: String = ""
@export var yaw_offset_deg: float = 0.0

var angle: float = 0.0

func _ready() -> void:
	if model_path != "" and ResourceLoader.exists(model_path):
		var sc := load(model_path) as PackedScene
		if sc != null:
			var inst := sc.instantiate() as Node3D
			var holder := Node3D.new()
			holder.add_child(inst)
			ModelFitScript.fit_by_max_dim(inst, target_size, 0.0)
			holder.rotation_degrees.y = yaw_offset_deg
			add_child(holder)

func _process(delta: float) -> void:
	angle += orbit_speed * delta
	var x := cos(angle) * orbit_radius
	var z := sin(angle) * orbit_radius
	var y := altitude + sin(angle * 2.0) * 2.5
	global_position = Vector3(x, y, z)
	# Face tangent along flight path
	var next_pos := Vector3(cos(angle + 0.05) * orbit_radius, y, sin(angle + 0.05) * orbit_radius)
	look_at(next_pos, Vector3.UP)

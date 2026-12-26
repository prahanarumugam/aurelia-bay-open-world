extends Node3D

const ModelFitScript := preload("res://scripts/systems/model_fit.gd")

@export var model_path: String = ""
@export var target_length: float = 5.2
@export var ground_offset: float = 0.18
@export var yaw_offset_deg: float = 0.0

func _ready() -> void:
	if model_path == "" or not ResourceLoader.exists(model_path):
		return
	var sc := load(model_path) as PackedScene
	if sc == null:
		return
	var inst := sc.instantiate() as Node3D
	add_child(inst)
	ModelFitScript.fit_by_max_dim(inst, target_length, ground_offset)
	rotation_degrees.y = yaw_offset_deg

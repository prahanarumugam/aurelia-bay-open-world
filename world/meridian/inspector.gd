extends "res://world/meridian/world_stream.gd"
@export var focus_target: Node3D
func _ready() -> void:
	super()
	place_focus(focus_target,true)

func _process(delta: float) -> void:
	super(delta)
	$"../DebugHUD/Panel/VBox/InfoLabel".text = "PORT MERIDIAN   %s   %s" % [center,focus.position.round()]
	$"../DebugHUD/Panel/VBox/VerifyLabel".text = "%d active tiles   %d horizon tiles   1024 total" % [loaded.size(),proxies.size()]

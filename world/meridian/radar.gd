extends Control

@onready var stream := get_tree().current_scene.get_node("Meridian")
var center := Vector2.INF

func _process(_delta: float) -> void:
	var actor: Node3D = stream.focus
	if actor == null: return
	var p := Vector2(actor.position.x,actor.position.z)
	if center.distance_squared_to(p)>0.16:
		center = p
		queue_redraw()

func _draw() -> void:
	if not is_instance_valid(stream): return
	for tile in stream.loaded.values():
		for road in tile.get_meta("roads",[]):
			var a := Vector2(road[0],road[2])-center
			var b := Vector2(road[3],road[5])-center
			if a.length_squared()>70000: continue
			var scale_px := Vector2(176,124)/260
			draw_line(Vector2(88,62)+a*scale_px,Vector2(88,62)+b*scale_px,Color("526579"),road[6]*0.47,true)

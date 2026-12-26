extends Control
## Road lines under the HUD minimap. Same scale as hud.gd (260 m across).

var world: Node3D

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	var here: Vector3 = world.actor().global_position
	for road: Dictionary in world.data.roads.values():
		var line := PackedVector2Array()
		for p: Array in road.points:
			line.append(Vector2((0.5 + (p[0] - here.x) / 260.0) * size.x, (0.5 + (p[2] - here.z) / 260.0) * size.y))
		draw_polyline(line, Color(0.75, 0.78, 0.82, 0.8), 3.0)

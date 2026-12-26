extends Control
## Full island map, toggled with M.

var world: Node3D

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and event.physical_keycode == KEY_M:
		visible = not visible

func _process(_delta: float) -> void:
	if visible:
		size = get_viewport_rect().size
		queue_redraw()

func _spot(x: float, z: float) -> Vector2:
	var scale_px := size.y / 5600.0
	return size * 0.5 + Vector2(x, z) * scale_px

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.16, 0.24, 0.94))
	var land := PackedVector2Array()
	for p: Array in world.data.coast:
		land.append(_spot(p[0], p[1]))
	draw_colored_polygon(land, Color(0.28, 0.42, 0.22))
	var lake: Dictionary = world.data.lake
	draw_circle(_spot(lake.x, lake.z), lake.rz * size.y / 5600.0, Color(0.12, 0.4, 0.55))
	for road: Dictionary in world.data.roads.values():
		var line := PackedVector2Array()
		for p: Array in road.points:
			line.append(_spot(p[0], p[2]))
		draw_polyline(line, Color(0.85, 0.85, 0.88), 2.0)
	var font := get_theme_default_font()
	var names := {"city": "Port Solace", "docks": "Docks", "airfield": "Airfield", "village": "Mirror Village", "farm": "Windmill Farm", "summit": "Mount Kestrel"}
	for key: String in names:
		var at: Vector3 = world.place(key)
		draw_string(font, _spot(at.x, at.z) - Vector2(40, 8), names[key], HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
	if GameManager.has_active_objective:
		var goal := GameManager.active_objective_pos
		draw_circle(_spot(goal.x, goal.z), 8.0, Color(1, 0.75, 0.15))
	var here: Vector3 = world.actor().global_position
	draw_circle(_spot(here.x, here.z), 6.0, Color(1, 0.25, 0.25))
	draw_string(font, Vector2(24, 36), "KESTREL REACH  —  M to close", HORIZONTAL_ALIGNMENT_LEFT, -1, 22)

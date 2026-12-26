extends "res://world/meridian/world_stream.gd"

var tick := 0.0
var last_lamps := Vector2i(-1,-1)

func _ready() -> void:
	super()
	place_focus($"../Player", true)
	for axis in [Vector3.RIGHT,Vector3.BACK]:
		for sign_value in [-1,1]:
			var size := Vector3(4,4000,16000) if axis.x else Vector3(16000,4000,4)
			_box_collision(self,axis*7998*sign_value,Basis.IDENTITY,size)

func _physics_process(delta: float) -> void:
	var car := GameManager.active_vehicle
	focus = car if car != null else GameManager.player
	if focus == null: return
	var pos := focus.global_position
	if pos.y < -1 or absf(pos.x)>7998 or absf(pos.z)>7998:
		if car:
			car.call("_recover_car",Vector3(3,21.8,35),PI)
		else:
			focus.global_position = Vector3(3,21.35,39)
			focus.set("velocity",Vector3.ZERO)
		place_focus(focus,true)
		GameManager.show_toast("Recovered downtown")
	tick -= delta
	if tick > 0: return
	tick = 0.2
	for parked in get_tree().get_nodes_in_group("vehicles"):
		if parked == car: continue
		var distant: bool = focus.global_position.distance_squared_to(parked.global_position)>350*350
		if parked.freeze != distant: parked.freeze = distant
		parked.visible = not distant
	var in_city := maxf(absf(pos.x),absf(pos.z)) < 350
	for group in [$"../NPCSpawner", $"../Traffic"]:
		group.process_mode = PROCESS_MODE_INHERIT if in_city else PROCESS_MODE_DISABLED
		group.visible = in_city
	if last_lamps != center and requested.is_empty():
		last_lamps = center
		var sky := $"../HarborAtmosphere"
		sky.lamp_positions.clear()
		for tile in loaded.values():
			for lamp in tile.get_meta("lamps", []):
				sky.register_lamp_emitter(tile.position + lamp.origin + Vector3.UP*4.5)

func set_wet(enabled: bool) -> void:
	road_material.set_shader_parameter("wet",float(enabled))

func set_dusk(enabled: bool) -> void:
	$"../HarborAtmosphere".set_time(19.4 if enabled else 15.2)

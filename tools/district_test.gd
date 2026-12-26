extends SceneTree
func _initialize(): run.call_deferred()
func run():
	change_scene_to_file("res://scenes/main/main.tscn")
	await scene_changed
	var world=current_scene.get_node("Meridian")
	for location in [Vector3(1250,23,125),Vector3(3600,80,4770),Vector3(2820,30,2670)]:
		current_scene.get_node("Player").position=location
		world.place_focus(current_scene.get_node("Player"),true)
		for i in 55: await process_frame
		var count=0
		for tile in world.loaded.values():
			for child in tile.get_children():
				if child.get_script()==load("res://world/meridian/district_life.gd"): count+=child.cars.size()
		print("REGION ",location," cars ",count," chunks ",world.loaded.size())
	print("PASS district loading")
	quit()

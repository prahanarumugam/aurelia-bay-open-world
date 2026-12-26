extends SceneTree
func _initialize(): run.call_deferred()
func run():
	change_scene_to_file("res://scenes/main/main.tscn")
	await scene_changed
	var world=current_scene.get_node("Meridian")
	var player=current_scene.get_node("Player")
	player.set_physics_process(false)
	var camera=Camera3D.new()
	current_scene.add_child(camera)
	camera.current=true
	for district in [["suburbs",Vector3(1250,21,125)],["industrial",Vector3(-625,21,-1125)],["rural",Vector3(3600,80,4770)],["mountain",Vector3(4250,453.1,-5180)]]:
		player.position=district[1]
		world.place_focus(player,true)
		camera.position=player.position+Vector3(65,36,65)
		camera.look_at(player.position+Vector3(0,6,0))
		for i in 80: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://OpenWorldProject/GeneratedAssets/district_"+district[0]+".png")
		print(district[0]," FPS ",Engine.get_frames_per_second())
	quit()

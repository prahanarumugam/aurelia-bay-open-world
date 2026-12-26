extends SceneTree
func _initialize():run.call_deferred()
func run():
	change_scene_to_file("res://scenes/main/main.tscn")
	await scene_changed
	var world=current_scene.get_node("Meridian")
	var player=current_scene.get_node("Player")
	player.set_physics_process(false)
	var camera=Camera3D.new()
	current_scene.add_child(camera)
	camera.current=true
	for setup in [["airport",Vector3(2420,28.11,2650),Vector3(2600,95,2810),Vector3(2490,40,2660)],["harbor",Vector3(-1280,4,-1130),Vector3(-1430,60,-1320),Vector3(-1280,15,-1180)]]:
		player.position=setup[1]
		world.place_focus(player,true)
		camera.position=setup[2]
		camera.look_at(setup[3])
		for i in 8:await physics_frame
		var q=PhysicsRayQueryParameters3D.create(player.position+Vector3.UP*3,player.position-Vector3.UP*2,1)
		var hit=world.get_world_3d().direct_space_state.intersect_ray(q)
		assert(not hit.is_empty() and absf(hit.position.y-player.position.y)<.3,"Missing access ground")
		print("PASS ",setup[0]," access collision at ",hit.position)
		for i in 80:await process_frame
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://OpenWorldProject/GeneratedAssets/"+setup[0]+"_integrated.png")
			print(setup[0]," FPS ",Engine.get_frames_per_second())
	quit()

extends SceneTree

func _initialize():
	run.call_deferred()

func check_transforms():
	for node in current_scene.find_children("*","Node3D",true,false):
		if not node.transform.is_finite():
			print("BAD NODE ",node.get_path(),node.transform)
			quit(2)
			return

func frames(n):
	for i in n:
		await physics_frame
		if i%15==0: check_transforms()

func key(code):
	var event = InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	await frames(5)
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	await frames(5)

func photo(label):
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("TEMP")+"/bay_"+label+".png")
	print(label, " fps ",Engine.get_frames_per_second()," draw calls ",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))

func run():
	change_scene_to_file("res://scenes/ui/main_menu.tscn")
	await scene_changed
	current_scene._on_play_pressed()
	await scene_changed
	var game = root.get_node("GameManager")
	var scene = current_scene
	var player = scene.get_node("Player")
	var car = scene.get_node("SupercarApex")
	var mission = scene.get_node("MissionManager")
	var world = scene.get_node("Meridian")
	var gun = player.weapon_mount
	await frames(140)
	print("spawn ",player.position," car ",car.position," weapon ",gun.attached_to_bone," targets ",get_nodes_in_group("quest_targets").size())
	assert(player.is_on_floor() and gun.attached_to_bone and world.loaded.size()==9)
	player.camera_pivot.rotation = Vector3(-0.19,0,0)
	await frames(9)
	await photo("street")
	for i in range(1,6):
		gun._equip(i)
		assert(gun._active_muzzle()!=null)
		gun._fire()
		assert(gun.mag_ammo[i]==gun.max_mag[i]-1)
	gun._equip(1)
	gun._start_reload()
	await frames(135)
	assert(gun.mag_ammo[1]==12)
	await key(KEY_V)
	assert(player.camera_pivot.first_person)
	await key(KEY_V)
	await key(KEY_F)
	assert(game.active_vehicle==car)
	Input.action_press("move_forward")
	await frames(125)
	Input.action_release("move_forward")
	print("drive ",car.position," speed ",car.linear_velocity.length()," mission ",mission.stage)
	assert(car.position.z<33 and mission.stage==1)
	await photo("drive")
	for pt in mission.checkpoints:
		await physics_frame
		car._recover_car(pt+Vector3.UP*0.5,PI)
		await frames(12)
		await process_frame
		print("checkpoint ",mission.cp_index," at ",car.position)
	print("position ",car.position)
	print("route stage ",mission.stage)
	assert(mission.stage==2)
	await frames(60)
	print("before exit ",car.position)
	await key(KEY_F)
	print("exit ",player.position)
	assert(game.active_vehicle==null)
	player.position = mission.contact_pos+Vector3(0,0.1,2)
	await frames(10)
	Input.action_press("interact")
	await process_frame
	await process_frame
	Input.action_release("interact")
	assert(mission.stage==3)
	for enemy in get_nodes_in_group("quest_targets"):
		player.position=enemy.position+Vector3(0,0.3,6)
		await frames(24)
		for i in 3:
			player.cam_node.look_at(enemy.position+Vector3.UP)
			gun._fire()
			await frames(15)
			await process_frame
		assert(enemy.is_dead)
	print("contract ",mission.stage," kills ",game.kills)
	assert(mission.stage==4)
	scene.get_node("HarborAtmosphere").set_time(23)
	await frames(30)
	await photo("night")
	player.position=Vector3(1525,60,0)
	await frames(35)
	assert(world.center.x==19 and car.freeze and world.loaded.size()==9)
	player.position=Vector3(3,22,39)
	await frames(65)
	assert(player.is_on_floor() and not car.freeze)
	print("PASS gameplay")
	game.return_to_main_menu()
	await scene_changed
	current_scene._on_world_inspector_pressed()
	await scene_changed
	await frames(25)
	assert(current_scene.get_node("ChunkManager").loaded.size()==9)
	print("PASS inspector")
	quit()

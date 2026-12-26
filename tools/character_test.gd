extends SceneTree
func _initialize(): run.call_deferred()
func run():
	change_scene_to_file("res://scenes/main/main.tscn")
	await scene_changed
	var player=current_scene.get_node("Player")
	for i in 75: await physics_frame
	player.position=Vector3(3,22,-40)
	for i in 30: await physics_frame
	var skel=player.weapon_mount._find_skeleton(player.visual_root)
	var original=[]
	for i in skel.get_bone_count():original.append(skel.get_bone_pose_scale(i))
	for state in ["Walk","Run","Jump"]:
		player.set_physics_process(false)
		player._play_anim(state,0)
		for i in 45:
			await process_frame
			for b in skel.get_bone_count():
				assert(skel.get_bone_global_pose(b).is_finite())
				assert(skel.get_bone_pose_scale(b).distance_to(original[b])<0.01,"Bone scale changed")
	print("PASS character bone scales in Walk Run Jump")
	player._play_anim("Idle",0.1)
	player.weapon_mount._equip(2)
	for i in 30:await process_frame
	assert(player.weapon_mount.aim_mod.support_hand>=0)
	if DisplayServer.get_name()!="headless":
		var camera=Camera3D.new()
		current_scene.add_child(camera)
		camera.position=player.position+Vector3(2.4,1.5,2.7)
		camera.look_at(player.position+Vector3.UP)
		camera.current=true
		for i in 30:await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://OpenWorldProject/GeneratedAssets/character_rifle.png")
	print("PASS rifle support arm")
	quit()


extends SceneTree
func _initialize(): run.call_deferred()
func run():
	change_scene_to_file("res://scenes/main/main.tscn")
	await scene_changed
	var world=current_scene.get_node("Meridian")
	var player=current_scene.get_node("Player")
	player.set_physics_process(false)
	var tested:=0
	for x in [3500,4000,4250,4500,4750,5000,5250]:
		player.position=Vector3(x,160,850)
		world.place_focus(player,true)
		for i in 3: await physics_frame
		var hit=world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x,200,850),Vector3(x,0,850),1))
		assert(not hit.is_empty(),"Missing viaduct collision")
		tested+=1
	print("PASS viaduct collision at ",tested," stations")
	player.position=Vector3(1250,21,125)
	world.place_focus(player,true)
	for i in 100: await process_frame
	var agents=[]
	for tile in world.loaded.values():
		for child in tile.get_children():
			if child.get_script()==load("res://world/meridian/district_life.gd") and not child.cars.is_empty():agents.append(child)
	assert(not agents.is_empty())
	var life=agents[0]
	var body=life.cars[0]
	var visited={}
	for i in 3000:
		life._physics_process(0.02)
		visited[body.get_meta("edge")]=true
	assert(visited.size()>3,"Traffic not traversing edges")
	print("PASS traffic visited ",visited.size()," edges")
	quit()

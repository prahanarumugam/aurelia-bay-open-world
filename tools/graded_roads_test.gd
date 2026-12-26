extends SceneTree
func _initialize(): run.call_deferred()
func run():
	change_scene_to_file("res://scenes/main/main.tscn")
	await scene_changed
	var world=current_scene.get_node("Meridian")
	var player=current_scene.get_node("Player")
	player.set_physics_process(false)
	var g=JSON.parse_string(FileAccess.get_file_as_string("res://world/meridian/traffic_graph.json"))
	var sampled={}
	var failures=[]
	var tested=0
	for edge in g.edges:
		if edge[3] not in ["rural","bridge","highway"]:continue
		var p=g.nodes[int(edge[0])]
		var q=g.nodes[int(edge[1])]
		var a=Vector3(p[0],p[1],p[2])
		var b=Vector3(q[0],q[1],q[2])
		var at=(a+b)*0.5
		var cell=Vector2i(floori(at.x/180),floori(at.z/180))
		if sampled.has(cell):continue
		sampled[cell]=true
		player.position=at
		world.place_focus(player,true)
		for i in 2:await physics_frame
		var query=PhysicsRayQueryParameters3D.create(at+Vector3.UP*4,at-Vector3.UP*2,1)
		var hit=world.get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty() or absf(hit.position.y-at.y)>.4:failures.append([at,hit.get("position",Vector3.INF)])
		tested+=1
	print("ROAD CONTACT samples ",tested," failures ",failures.size())
	for f in failures.slice(0,12):print(f)
	assert(failures.is_empty())
	quit()

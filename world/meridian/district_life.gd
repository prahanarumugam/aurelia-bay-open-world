extends Node3D
const TRAFFIC = preload("res://scripts/traffic/boulevard_traffic.gd")
const PEOPLE = preload("res://scripts/systems/npc_spawner.gd")
static var graph: Dictionary = {}
static var nearest_nodes: Dictionary = {}
var cars: Array = []
var population: Array = []
var segments: Array = []
var elapsed := 0.0

func build(roads: Array, key: Vector2i) -> void:
	if graph.is_empty(): graph = JSON.parse_string(FileAccess.get_file_as_string("res://world/meridian/traffic_graph.json"))
	if absi(key.x-16)<1 and absi(key.y-16)<1: return
	for road in roads:
		if road[7] in ["runway","taxiway"]: continue
		var a := Vector3(road[0],road[1],road[2])
		var b := Vector3(road[3],road[4],road[5])
		if a.distance_to(b)>12 and a.y>1: segments.append(road)

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed<0.5: return
	elapsed=0
	var actor: Node3D = GameManager.active_vehicle if GameManager.active_vehicle else GameManager.player
	if actor==null: return
	if actor.global_position.distance_to(get_parent().position+Vector3(250,actor.position.y,250))>380:
		for item in cars+population:
			if is_instance_valid(item): item.queue_free()
		cars.clear()
		population.clear()
		return
	if not cars.is_empty() or segments.is_empty(): return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(get_parent().name)
	for i in mini(2,segments.size()):
		var road: Array = segments[rng.randi_range(0,segments.size()-1)]
		var a := Vector3(road[0],road[1],road[2])
		var b := Vector3(road[3],road[4],road[5])
		var dir := (b-a).normalized()
		var side := Vector3(-dir.z,0,dir.x)
		var body := AnimatableBody3D.new()
		body.sync_to_physics=false
		body.collision_layer=4
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size=Vector3(1.9,1.4,4.5)
		shape.shape=box
		shape.position.y=0.8
		body.add_child(shape)
		var def: Dictionary = TRAFFIC.CAR_DEFS[rng.randi_range(0,5)]
		var visual: Node3D = load(def.path).instantiate()
		body.add_child(visual)
		PEOPLE.ModelFitScript.fit_by_max_dim(visual,def.len,0.04)
		add_child(body)
		body.global_position=a+side*float(road[6])*0.23
		body.rotation.y=atan2(dir.x,dir.z)
		cars.append(body)
		var npc: CharacterBody3D = preload("res://scenes/npc/pedestrian.tscn").instantiate()
		var start := a+side*(float(road[6])*0.5+1.5)
		var finish := b+side*(float(road[6])*0.5+1.5)
		npc.waypoints.assign([start,finish])
		var model: Node3D = PEOPLE.CIVILIANS[i%2].instantiate()
		npc.get_node("VisualRoot").add_child(model)
		PEOPLE.ModelFitScript.fit_by_height(model,1.74)
		add_child(npc)
		npc.global_position=start
		population.append(npc)
		body.set_meta("a",body.global_position)
		body.set_meta("b",b+side*float(road[6])*0.23)
		body.set_meta("t",0.0)
		var best := INF
		var selected := 0
		for n in graph.nodes.size():
			var point := _point(n)
			var distance := point.distance_squared_to(a)
			if distance<best:
				best=distance
				selected=n
		var options: Array=graph.adj.get(str(selected),[])
		if not options.is_empty(): _set_edge(body,int(options[0]),selected)

func _physics_process(delta: float) -> void:
	for body in cars:
		var a: Vector3=body.get_meta("a")
		var b: Vector3=body.get_meta("b")
		var actor: Node3D=GameManager.active_vehicle if GameManager.active_vehicle else GameManager.player
		if actor and body.global_position.distance_to(actor.global_position)<8: continue
		var t: float=body.get_meta("t")
		t += delta*6/maxf(a.distance_to(b),1)
		if t>=1:
			t=0
			var at: int=body.get_meta("to")
			var options: Array=graph.adj.get(str(at),[]).duplicate()
			if options.size()>1: options.erase(body.get_meta("edge"))
			if options.is_empty(): continue
			_set_edge(body,int(options.pick_random()),at)
			a=body.get_meta("a")
			b=body.get_meta("b")
		body.set_meta("t",t)
		var target := a.lerp(b,t)
		var forward := (b-a).normalized()
		var query := PhysicsRayQueryParameters3D.create(body.global_position+Vector3.UP*0.8,body.global_position+Vector3.UP*0.8+forward*8.0,2|4|8,[body.get_rid()])
		if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			body.set_meta("t",maxf(0,t-delta*6/maxf(a.distance_to(b),1)))
			continue
		body.global_position=body.global_position.move_toward(target,delta*9.0)
		body.rotation.y=lerp_angle(body.rotation.y,float(body.get_meta("yaw",body.rotation.y)),minf(1,delta*4))

func _point(index: int) -> Vector3:
	var p: Array=graph.nodes[index]
	return Vector3(p[0],p[1],p[2])

func _set_edge(body: Node3D, edge_id: int, origin: int) -> void:
	var edge: Array=graph.edges[edge_id]
	var target: int=int(edge[1]) if int(edge[0])==origin else int(edge[0])
	var a:=_point(origin)
	var b:=_point(target)
	var direction: Vector3=(b-a).normalized()
	var offset:=Vector3(-direction.z,0,direction.x)*minf(3.0,float(edge[2])*0.22)
	body.set_meta("edge",edge_id)
	body.set_meta("to",target)
	body.set_meta("a",a+offset)
	body.set_meta("b",b+offset)
	body.set_meta("yaw",atan2(direction.x,direction.z))

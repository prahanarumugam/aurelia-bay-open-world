extends RefCounted
## Instanced palms and street furniture, plus street signs, from kestrel_data.json.

const CELL := 320.0
const RANGE := {"palm_tall": 900.0, "palm_short": 520.0, "palm_bent": 700.0, "pine": 1500.0, "shrub": 240.0,
	"streetlight": 320.0, "signal": 320.0, "bench": 140.0, "bin": 120.0, "hydrant": 100.0}
const SOLID := {"palm_tall": 0.3, "palm_bent": 0.3, "streetlight": 0.14, "signal": 0.14}

static func build(world: Node3D) -> void:
	var library: Node3D = load("res://assets/original_island/kestrel_props.glb").instantiate()
	var meshes := {}
	for node: MeshInstance3D in library.find_children("*", "MeshInstance3D", true, false):
		meshes[String(node.name)] = node.mesh
	library.free()
	var root := Node3D.new()
	root.name = "Scenery"
	world.add_child(root)
	for kind: String in world.data.props:
		var cells := {}
		for p: Array in world.data.props[kind]:
			var key := Vector2i(floori(p[0] / CELL), floori(p[2] / CELL))
			if not cells.has(key):
				cells[key] = []
			cells[key].append(p)
		for key: Vector2i in cells:
			var list: Array = cells[key]
			var centre := Vector3((key.x + 0.5) * CELL, 0, (key.y + 0.5) * CELL)
			var multi := MultiMesh.new()
			multi.transform_format = MultiMesh.TRANSFORM_3D
			multi.mesh = meshes[kind]
			multi.instance_count = list.size()
			for i in list.size():
				var p: Array = list[i]
				var basis := Basis(Vector3.UP, p[3]).scaled(Vector3.ONE * p[4])
				multi.set_instance_transform(i, Transform3D(basis, Vector3(p[0], p[1], p[2]) - centre))
			var node := MultiMeshInstance3D.new()
			node.multimesh = multi
			node.position = centre
			node.visibility_range_end = RANGE[kind] + CELL * 0.7
			if not (kind.begins_with("palm") and world.ultra):
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(node)
		if SOLID.has(kind):
			var body := StaticBody3D.new()
			root.add_child(body)
			var shape := CylinderShape3D.new()
			shape.radius = SOLID[kind]
			shape.height = 5.0
			for p: Array in world.data.props[kind]:
				var hit := CollisionShape3D.new()
				hit.shape = shape
				hit.position = Vector3(p[0], p[1] + 2.5, p[2])
				body.add_child(hit)
	for sign_data: Array in world.data.signs:
		var at := Vector3(sign_data[0], sign_data[1], sign_data[2])
		var pole := MeshInstance3D.new()
		var rod := CylinderMesh.new()
		rod.top_radius = 0.05
		rod.bottom_radius = 0.05
		rod.height = 3.0
		pole.mesh = rod
		pole.position = at + Vector3.UP * 1.5
		pole.visibility_range_end = 120.0
		root.add_child(pole)
		for i in 2:
			var label := Label3D.new()
			label.text = " %s " % sign_data[3 + i]
			label.font_size = 64
			label.pixel_size = 0.005
			label.modulate = Color.WHITE
			label.outline_modulate = Color(0.02, 0.32, 0.16)
			label.outline_size = 40
			label.position = at + Vector3.UP * (3.15 + i * 0.42)
			label.rotation.y = i * PI * 0.5
			label.double_sided = true
			label.visibility_range_end = 120.0
			root.add_child(label)

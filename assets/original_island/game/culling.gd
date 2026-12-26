extends Node
## Puts distant cars and pedestrians to sleep; they wake as the player gets close.

const CAR_RANGE := 110.0
const PERSON_RANGE := 80.0
const INTERVAL := 0.4

var world: Node3D
var wait := 0.0

func _ready() -> void:
	process_physics_priority = -10

func _physics_process(delta: float) -> void:
	wait -= delta
	if wait > 0.0:
		return
	wait = INTERVAL
	var here: Vector3 = world.actor().global_position
	for car: VehicleBody3D in get_tree().get_nodes_in_group("vehicles"):
		# a sleeping car stays solid, it just stops simulating
		car.disable_mode = CollisionObject3D.DISABLE_MODE_MAKE_STATIC
		var near := car == GameManager.active_vehicle or car.global_position.distance_to(here) < CAR_RANGE
		_set_awake(car, near)
	for person: Node3D in get_tree().get_nodes_in_group("pedestrians"):
		var near := person.global_position.distance_to(here) < PERSON_RANGE
		person.visible = near
		_set_awake(person, near)

func _set_awake(node: Node, awake: bool) -> void:
	var mode := Node.PROCESS_MODE_INHERIT if awake else Node.PROCESS_MODE_DISABLED
	if node.process_mode != mode:
		node.process_mode = mode

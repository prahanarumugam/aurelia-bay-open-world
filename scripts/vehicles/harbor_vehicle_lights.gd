extends Node3D

var night_level := 0.0
var headlamps: Array[SpotLight3D] = []
var tail_lights: Array[OmniLight3D] = []
var head_materials: Array[StandardMaterial3D] = []
var tail_materials: Array[StandardMaterial3D] = []
var chassis: Node3D
var vehicle: VehicleBody3D


func _ready() -> void:
	add_to_group("harbor_vehicle_lights")
	vehicle = get_parent() as VehicleBody3D
	chassis = vehicle.get_node_or_null("ChassisModel") as Node3D
	if chassis == null:
		chassis = vehicle.get_node_or_null("ChassisVisual") as Node3D
	if chassis == null:
		set_process(false)
		return
	_refinish_chassis()
	var bounds := (vehicle.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	var forward_plus := RenderingServer.get_current_rendering_method() == "forward_plus"
	var beam_origins := [-1.0, 1.0] if forward_plus else [0.0]
	for side: float in beam_origins:
		var x := side * bounds.size.x * 0.34
		var lamp := SpotLight3D.new()
		lamp.position = Vector3(x, 0.62, bounds.size.z * 0.5 - 0.16)
		lamp.rotation = Vector3(-0.083, PI, 0)
		lamp.light_color = Color(0.91, 0.95, 1.0)
		lamp.spot_angle = 31.0 if forward_plus else 37.0
		lamp.spot_range = 39.0 if forward_plus else 32.0
		lamp.spot_attenuation = 1.4
		lamp.hide()
		add_child(lamp)
		headlamps.append(lamp)
	for side: float in beam_origins:
		var x := side * bounds.size.x * 0.34
		var tail := OmniLight3D.new()
		tail.position = Vector3(x, 0.48, -bounds.size.z * 0.5 - 0.06)
		tail.light_color = Color(1.0, 0.10, 0.04)
		tail.omni_range = 3.3 if forward_plus else 2.6
		tail.hide()
		add_child(tail)
		tail_lights.append(tail)


func _process(_delta: float) -> void:
	var driving := GameManager.active_vehicle == vehicle
	var on := driving and night_level > 0.10
	var braking := driving and vehicle.brake >= 28.0
	for lamp in headlamps:
		lamp.visible = on
		lamp.light_energy = 7.2 * night_level
	for tail in tail_lights:
		tail.visible = on or braking
		tail.light_energy = 1.35 if braking else 0.5 * night_level
	for mat in head_materials:
		mat.emission_enabled = true
		mat.emission_energy_multiplier = 3.2 * night_level if on else 0.08
	for mat in tail_materials:
		mat.emission_enabled = true
		mat.emission_energy_multiplier = 2.8 if braking else (1.45 * night_level if on else 0.18)


func _refinish_chassis() -> void:
	var remaps := {}
	for mesh: MeshInstance3D in chassis.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		for surface in mesh.mesh.get_surface_count():
			var original := mesh.get_active_material(surface) as StandardMaterial3D
			if original == null:
				continue
			if not remaps.has(original):
				remaps[original] = _refinish_material(original)
			var finish := remaps[original] as StandardMaterial3D
			if finish != null:
				mesh.set_surface_override_material(surface, finish)


func _refinish_material(original: StandardMaterial3D) -> StandardMaterial3D:
	var name_lower := original.resource_name.to_lower()
	var paint := name_lower in ["bodypaint", "blinn8"] or name_lower.begins_with("0.933333_0.498039")
	var glass := name_lower.contains("glass") or name_lower == "blinn6"
	var front := name_lower.contains("headlight")
	var rear := name_lower.contains("taillight")
	if not (paint or glass or front or rear):
		return null
	var finish := original.duplicate() as StandardMaterial3D
	if paint:
		finish.roughness = 0.18
		finish.metallic = 0.56
		finish.metallic_specular = 0.65
		finish.clearcoat_enabled = true
		finish.clearcoat = 0.94
		finish.clearcoat_roughness = 0.06
	elif glass:
		finish.roughness = 0.06
		finish.metallic = 0.25
		finish.metallic_specular = 0.85
	elif front:
		head_materials.append(finish)
	elif rear:
		tail_materials.append(finish)
	return finish

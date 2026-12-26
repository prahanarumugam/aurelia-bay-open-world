extends Node3D

@export_range(5.0, 90.0, 1.0) var cycle_minutes := 28.0
@onready var world_environment: WorldEnvironment = $"../WorldEnvironment"
@onready var sun: DirectionalLight3D = $"../Sun"
@onready var moon: DirectionalLight3D = $"../Moon"

const SKY_SHADER := preload("res://shaders/harbor_sky.gdshader")
const LAMP_RADIUS := 52.0
var sky_material: ShaderMaterial
var lamps: Array[SpotLight3D] = []
var probes: Array[ReflectionProbe] = []
var lamp_positions := PackedVector3Array()
var night_level := 0.0
var lighting_accumulator := 0.0
var sky_accumulator := 0.0
var lamp_accumulator := 0.0
var resolution_accumulator := 0.0
var recovery_samples := 0


func _ready() -> void:
	sky_material = ShaderMaterial.new()
	sky_material.shader = SKY_SHADER
	var sky := Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	world_environment.environment.sky = sky
	for marker: Node3D in get_tree().get_nodes_in_group("harbor_lamp_emitter"):
		lamp_positions.append(marker.global_position)
	var light_limit := 6 if RenderingServer.get_current_rendering_method() == "forward_plus" else 2
	for i in light_limit:
		var lamp := SpotLight3D.new()
		lamp.name = "StreetlightPool%d" % i
		lamp.rotation.x = -PI * 0.5
		lamp.light_color = Color(1.0, 0.76, 0.45)
		lamp.spot_range = 24.0
		lamp.spot_angle = 74.0
		lamp.spot_attenuation = 1.22
		lamp.light_specular = 0.55
		lamp.hide()
		add_child(lamp)
		lamps.append(lamp)
	SettingsManager.settings_changed.connect(_apply_render_profile)
	_apply_render_profile()
	set_time(GameManager.current_time_hours)


func _process(delta: float) -> void:
	GameManager.current_time_hours = fposmod(GameManager.current_time_hours + delta * 24.0 / (cycle_minutes * 60.0), 24.0)
	lighting_accumulator += delta
	sky_accumulator += delta
	lamp_accumulator += delta
	if lighting_accumulator >= 0.08:
		lighting_accumulator = 0.0
		var refresh_sky := sky_accumulator >= 2.0
		_update_lighting(refresh_sky)
		if refresh_sky:
			sky_accumulator = 0.0
	if lamp_accumulator >= 0.28:
		lamp_accumulator = 0.0
		_update_local_lamps()
	if RenderingServer.get_current_rendering_method() == "mobile" and SettingsManager.graphics_preset >= SettingsManager.GraphicsPreset.MEDIUM:
		resolution_accumulator += delta
		if resolution_accumulator >= 1.8:
			resolution_accumulator = 0.0
			_adapt_mobile_resolution()


func _exit_tree() -> void:
	if RenderingServer.get_current_rendering_method() == "mobile" and SettingsManager.graphics_preset >= SettingsManager.GraphicsPreset.MEDIUM:
		get_viewport().scaling_3d_scale = 1.0


func _adapt_mobile_resolution() -> void:
	var view := get_viewport()
	var fps := Engine.get_frames_per_second()
	if fps < 27.0:
		view.scaling_3d_scale = maxf(0.70, view.scaling_3d_scale - 0.08)
		recovery_samples = 0
	elif fps >= 29.0:
		recovery_samples += 1
		if recovery_samples >= 4:
			view.scaling_3d_scale = minf(1.0, view.scaling_3d_scale + 0.04)
			recovery_samples = 0
	else:
		recovery_samples = 0


func register_lamp_emitter(world_pos: Vector3) -> void:
	lamp_positions.append(world_pos)


func set_time(hour: float) -> void:
	GameManager.current_time_hours = fposmod(hour, 24.0)
	_update_lighting(true)
	_update_local_lamps()


func _update_lighting(refresh_sky: bool) -> void:
	var hour := GameManager.current_time_hours
	var day_path := (hour - 5.5) / 15.0
	var altitude := sin(day_path * PI)
	if day_path < 0.0 or day_path > 1.0:
		altitude = -sin(fposmod(hour - 20.5, 24.0) / 9.0 * PI)
	var sun_height := asin(clampf(0.94 * altitude, -1.0, 1.0))
	var azimuth := deg_to_rad(139.0 + clampf(day_path, 0.0, 1.0) * 218.0)
	var daylight := smoothstep(-0.09, 0.23, altitude)
	var golden := smoothstep(-0.13, 0.04, altitude) * (1.0 - smoothstep(0.16, 0.45, altitude))
	night_level = 1.0 - smoothstep(-0.16, 0.10, altitude)

	sun.rotation = Vector3(-sun_height, azimuth, 0)
	sun.light_color = Color(1.0, 0.96, 0.89).lerp(Color(1.0, 0.60, 0.30), golden * 0.84)
	sun.light_energy = 1.85 * smoothstep(-0.035, 0.28, altitude)
	sun.shadow_enabled = sun.light_energy > 0.12
	moon.rotation = Vector3(-maxf(0.14, -sun_height), azimuth + PI, 0.0)
	moon.light_color = Color(0.56, 0.72, 1.0)
	moon.light_energy = 0.52 * night_level
	var env := world_environment.environment
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_sky_contribution = lerpf(0.68, 0.82, daylight)
	env.ambient_light_color = Color(0.32, 0.44, 0.68).lerp(Color(0.68, 0.82, 0.96), daylight)
	env.ambient_light_energy = lerpf(0.46, 0.72, daylight)
	env.fog_enabled = true
	env.fog_light_color = Color(0.08, 0.12, 0.20).lerp(Color(0.72, 0.84, 0.95), daylight).lerp(Color(0.84, 0.50, 0.32), golden * 0.46)
	env.fog_density = lerpf(0.00046, 0.00095, maxf(night_level * 0.58, golden * 0.85))
	env.fog_aerial_perspective = 0.48
	env.fog_sky_affect = 0.28
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = lerpf(1.18, 0.94, daylight) + golden * 0.12
	env.tonemap_white = 5.5
	env.glow_enabled = true
	env.glow_normalized = true
	env.glow_intensity = lerpf(0.55, 0.30, daylight)
	env.glow_strength = 0.80
	env.glow_bloom = lerpf(0.06, 0.03, daylight)
	env.glow_hdr_threshold = lerpf(1.02, 1.22, daylight)
	env.glow_hdr_scale = 2.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.set_glow_level(0, 0.0)
	env.set_glow_level(1, 0.65)
	env.set_glow_level(2, 1.0)
	env.set_glow_level(3, 0.45)
	env.set_glow_level(4, 0.0)
	env.set_glow_level(5, 0.0)
	env.set_glow_level(6, 0.0)
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.07
	env.adjustment_saturation = 1.09
	env.adjustment_brightness = 1.0
	RenderingServer.global_shader_parameter_set("harbor_night", night_level)
	get_tree().set_group("harbor_vehicle_lights", "night_level", night_level)
	get_tree().set_group("harbor_night_signs", "visible", night_level > 0.48)
	for probe in probes:
		probe.intensity = lerpf(0.75, 0.22, night_level)
	if refresh_sky:
		sky_material.set_shader_parameter("drift",Time.get_ticks_msec()*0.001)
		sky_material.set_shader_parameter("zenith", Color(0.025, 0.055, 0.13).lerp(Color(0.11, 0.38, 0.82), daylight))
		sky_material.set_shader_parameter("horizon", Color(0.09, 0.15, 0.26).lerp(Color(0.64, 0.78, 0.90), daylight).lerp(Color(0.98, 0.48, 0.24), golden * 0.72))
		sky_material.set_shader_parameter("cloud_tint", Color(0.11, 0.15, 0.24).lerp(Color(0.99, 0.98, 0.96), daylight).lerp(Color(1.0, 0.72, 0.46), golden * 0.68))
		sky_material.set_shader_parameter("cloud_shadow", Color(0.04, 0.07, 0.14).lerp(Color(0.58, 0.70, 0.84), daylight).lerp(Color(0.60, 0.42, 0.45), golden * 0.56))
		sky_material.set_shader_parameter("night", night_level)
		sky_material.set_shader_parameter("twilight", golden)


func _update_local_lamps() -> void:
	var camera := get_viewport().get_camera_3d()
	if night_level < 0.04 or camera == null:
		for lamp in lamps:
			lamp.hide()
		return
	var nearby: Array[Vector2] = []
	for i in lamp_positions.size():
		var distance := camera.global_position.distance_squared_to(lamp_positions[i])
		if distance < LAMP_RADIUS * LAMP_RADIUS:
			nearby.append(Vector2(distance, i))
	nearby.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	for i in lamps.size():
		var lamp := lamps[i]
		lamp.visible = i < nearby.size()
		if lamp.visible:
			lamp.global_position = lamp_positions[int(nearby[i].y)]
			lamp.light_energy = 7.8 * night_level


func _apply_render_profile() -> void:
	if RenderingServer.get_current_rendering_method() != "forward_plus":
		return
	var env := world_environment.environment
	var quality: int = SettingsManager.graphics_preset
	env.ssao_enabled = quality >= SettingsManager.GraphicsPreset.MEDIUM
	env.ssao_radius = 1.8
	env.ssao_intensity = 1.65
	env.ssil_enabled = quality == SettingsManager.GraphicsPreset.HIGH
	env.ssil_radius = 3.2
	env.ssr_enabled = quality == SettingsManager.GraphicsPreset.HIGH
	env.ssr_max_steps = 40
	env.volumetric_fog_enabled = quality == SettingsManager.GraphicsPreset.HIGH
	env.volumetric_fog_density = 0.0022
	env.volumetric_fog_albedo = Color(0.84, 0.90, 0.96)
	env.volumetric_fog_length = 160.0
	get_viewport().use_occlusion_culling = true
	get_viewport().use_taa = quality == SettingsManager.GraphicsPreset.HIGH
	if get_viewport().use_taa:
		get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	if probes.is_empty():
		for location in [Vector3(1, 25.5, 35), Vector3(-37, 25.5, 9)]:
			var probe := ReflectionProbe.new()
			probe.position = location
			probe.size = Vector3(45.0, 22.0, 44.0)
			probe.max_distance = 72.0
			probe.box_projection = true
			probe.interior = false
			probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
			add_child(probe)
			probes.append(probe)

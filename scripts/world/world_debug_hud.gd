extends CanvasLayer

@export var chunk_manager: Node

@onready var info_label: Label = $Panel/VBox/InfoLabel
@onready var perf_label: Label = $Panel/VBox/PerfLabel
@onready var verify_label: Label = $Panel/VBox/VerifyLabel

var latest_stats: Dictionary = {}

func _ready() -> void:
	if chunk_manager != null and chunk_manager.has_signal("stats_updated"):
		chunk_manager.stats_updated.connect(_on_stats)

func _on_stats(info: Dictionary) -> void:
	latest_stats = info

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_V:
		if chunk_manager != null and chunk_manager.has_method("set_view_radius"):
			var next_r := 2 if int(chunk_manager.get("view_radius")) == 1 else 1
			chunk_manager.call("set_view_radius", next_r)

func _process(delta: float) -> void:
	var fps := Engine.get_frames_per_second()
	var ft_ms := delta * 1000.0
	var mem_mb := Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0)
	perf_label.text = "FPS: %d  |  Frame: %.1f ms  |  RAM: %.1f MB" % [fps, ft_ms, mem_mb]

	if latest_stats.is_empty():
		return
	var wp: Vector3 = latest_stats["world_pos"]
	info_label.text = (
		"CHUNK: (%d, %d)  •  REGION: %s\n" +
		"POS: (%.0f, %.0f, %.0f) m\n" +
		"ACTIVE: %d / %d (%s)  |  UNLOADED: %d"
	) % [
		latest_stats["cx"], latest_stats["cz"], latest_stats["biome"],
		wp.x, wp.y, wp.z,
		latest_stats["loaded"], latest_stats["total"], latest_stats["view_grid"],
		latest_stats["unloaded"],
	]
	verify_label.text = "SEAMS: %s" % latest_stats["verify"]

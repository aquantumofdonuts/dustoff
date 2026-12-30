extends CanvasLayer

@onready var overlay: ColorRect = $Overlay

func _ready() -> void:
	layer = 100
	overlay.color = Color.BLACK
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.modulate.a = 0.0

func apply_scale_mode_for(_path: String) -> void:
	get_window().content_scale_size = Vector2i(1280,720)

func transition_to(path: String) -> void:
	if GameState.input_locked: return
	GameState.input_locked = true
	await create_tween().tween_property(overlay,"modulate:a",1.0,0.3).finished
	var err := get_tree().change_scene_to_file(path)
	if err == OK:
		await get_tree().scene_changed
	else:
		push_error("Cannot open %s (%s)" % [path,error_string(err)])
	await create_tween().tween_property(overlay,"modulate:a",0.0,0.3).finished
	GameState.input_locked = false

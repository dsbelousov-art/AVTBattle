extends Control

const DESIGN_SIZE := Vector2i(1360, 1080)
const MAX_WINDOW_SCALE := 2.0
const SCREEN_PADDING := Vector2i(24, 48)

func _ready() -> void:
	_fit_window_to_screen()
	if RunState.ribbon.is_empty():
		GameState.show_meta()
	else:
		GameState.show_run()

func _fit_window_to_screen() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var window := get_window()
	if window.mode != Window.MODE_WINDOWED:
		return
	var usable_rect := DisplayServer.screen_get_usable_rect(window.current_screen)
	var available_size := usable_rect.size - SCREEN_PADDING
	if available_size.x <= 0 or available_size.y <= 0:
		return
	var window_scale := minf(MAX_WINDOW_SCALE, minf(
		float(available_size.x) / DESIGN_SIZE.x,
		float(available_size.y) / DESIGN_SIZE.y
	))
	window.size = Vector2i(
		roundi(DESIGN_SIZE.x * window_scale),
		roundi(DESIGN_SIZE.y * window_scale)
	)
	window.position = usable_rect.position + (usable_rect.size - window.size) / 2

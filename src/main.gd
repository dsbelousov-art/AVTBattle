extends Control

func _ready() -> void:
	if RunState.reel.is_empty():
		GameState.start_new_run()
	else:
		GameState.show_run()

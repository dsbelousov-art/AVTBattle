extends Control

func _ready() -> void:
	if RunState.reel.is_empty():
		GameState.show_balance()
	else:
		GameState.show_run()

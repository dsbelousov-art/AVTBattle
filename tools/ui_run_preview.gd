extends SceneTree

var RunState: Node
var GameState: Node

const OUTPUT := "res://assets/ui_concepts"

func _initialize() -> void:
	call_deferred("_render")

func _render() -> void:
	RunState = root.get_node("RunState")
	GameState = root.get_node("GameState")
	var window_size := Vector2i(1360, 1080)
	var suffix := ""
	var preview_screen := "run"
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--size="):
			var parts := argument.trim_prefix("--size=").split("x")
			if parts.size() == 2:
				window_size = Vector2i(int(parts[0]), int(parts[1]))
				suffix = "_%dx%d" % [window_size.x, window_size.y]
		elif argument == "--screen=shop":
			preview_screen = "shop"
	root.size = window_size
	root.content_scale_size = Vector2i(1360, 1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	if OS.get_cmdline_user_args().has("--check-fullscreen"):
		var event := InputEventKey.new()
		event.keycode = KEY_F11
		event.pressed = true
		GameState._unhandled_input(event)
		await process_frame
		await process_frame
		if root.mode != Window.MODE_FULLSCREEN:
			push_error("F11 did not enter fullscreen mode")
			quit(1)
			return
		GameState._unhandled_input(event)
		await process_frame
		await process_frame
		if root.mode != Window.MODE_WINDOWED:
			push_error("F11 did not restore windowed mode")
			quit(1)
			return
		root.size = window_size
		print("F11 fullscreen toggle OK")
		quit()
		return
	RunState.start_run(4242)
	RunState.wave = 5
	RunState.gold = 184
	RunState.army_roster = BalanceData.get_data()["run"]["starting_army"].duplicate()
	RunState.normalize_army()
	RunState.spell_hand = [{"uid": 1, "id": "heal_area"}] if preview_screen == "shop" else [
		{"uid": 1, "id": "heal_area"}, {"uid": 2, "id": "meteor"}, {"uid": 3, "id": "wall"}
	]
	if preview_screen == "shop":
		var shop_screen: Node = load("res://scenes/screens/shop_screen.tscn").instantiate()
		root.add_child(shop_screen)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		_save("%s/implemented_shop%s.png" % [OUTPUT, suffix])
		shop_screen._toggle_ribbon_editor()
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		_save("%s/implemented_shop_editor%s.png" % [OUTPUT, suffix])
		quit()
		return
	var screen: Node = load("res://scenes/screens/run_screen.tscn").instantiate()
	root.add_child(screen)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	_save("%s/implemented_reserve%s.png" % [OUTPUT, suffix])
	screen._select_difficulty(1)
	screen._recruit("guardian")
	await create_timer(1.2).timeout
	await RenderingServer.frame_post_draw
	_save("%s/implemented_muster%s.png" % [OUTPUT, suffix])
	screen._audio.stop_effects()
	quit()

func _save(path: String) -> void:
	var error := root.get_texture().get_image().save_png(path)
	if error != OK:
		push_error("Failed to save %s: %s" % [path, error_string(error)])
		quit(1)
		return
	print("Saved ", path)

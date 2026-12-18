extends SceneTree

var OUT := OS.get_environment("AVT_PREVIEW_DIR") if OS.has_environment("AVT_PREVIEW_DIR") else "res://docs/forge/stage4/"
var screen: Node
var failures := 0

func _initialize() -> void:
	call_deferred("_render")

func _render() -> void:
	var state := root.get_node("RunState")
	root.content_scale_size = Vector2i(1360,1080)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	for resolution in [Vector2i(1360,1080),Vector2i(1280,720),Vector2i(1920,1080)]:
		root.size = resolution
		await process_frame
		state.start_run(4242)
		if resolution.x == 1360:
			state.ribbon = ["guardian", "archer", "guardian", "guardian", "guardian", "guardian"]
		state.wave = 5
		state.gold = 184
		state.retries_left = 1
		state.spell_hand = [{"uid":1,"id":"heal_area"},{"uid":2,"id":"meteor"},{"uid":3,"id":"wall"}]
		screen = load("res://scenes/screens/run_screen.tscn").instantiate()
		root.add_child(screen)
		await _capture("difficulty")
		screen._difficulty_buttons[1].pressed.emit()
		await _capture("muster")
		var field = screen._field
		var boss_view = field._views[screen._enemies.back().uid]
		field._update_hover(boss_view.position)
		_test(field._tooltip.visible and field._tooltip.text.contains(boss_view.unit.data.display_name),"Подсказка бойца")
		_test(Rect2(Vector2.ZERO, field.size).encloses(field._tooltip.get_rect()),"Границы подсказки")
		field._update_hover(Vector2(-1,-1))
		_test(not field._tooltip.visible,"Скрытие подсказки")
		var stock: Array = state.ribbon.duplicate()
		var confirm: Vector2 = screen._confirm_recruit.get_global_rect().get_center()
		_mouse(confirm,0)
		_mouse(confirm,1)
		_mouse(confirm,-1)
		_test(screen._spinning,"Запуск барабана")
		while screen._spinning:
			await process_frame
		_test(state.ribbon == stock and state.musters_left == state.max_musters_per_wave()-1,"Прокрутка без расхода символов")
		await _capture("spin")
		await screen._spin(1)
		_test(screen._ribbon.redraws_left == 0,"Повтор столбца")
		screen._fight_button.pressed.emit()
		await create_timer(0.7).timeout
		await _capture("battle")
		if screen._phase == "battle":
			var card: Control = screen._spell_hand._cards[1]
			var from := card.get_global_rect().get_center()
			var to: Vector2 = screen._field.get_global_rect().get_center()
			_mouse(from,0)
			_mouse(from,1)
			_mouse(from-Vector2(0,40),0,Vector2(0,-40))
			await process_frame
			_test(screen._awaiting_spell_target,"Замедление при переносе")
			_mouse(to,0,to-from)
			await process_frame
			_mouse(to,-1)
			await process_frame
			_test(not screen._awaiting_spell_target and state.spell_hand[1].get("used",false),"Перенос на поле")
		for i in range(120):
			if not screen._battle_active:
				break
			screen._process(0.5)
		await create_timer(float(BalanceData.get_data()["timing"]["result_delay"])+0.25).timeout
		_test(screen._phase == "result","Окончание боя")
		await _capture("result")
		screen._audio.stop_effects()
		screen.queue_free()
		await process_frame
	print("Проверка экрана кампании. Ошибок: ",failures)
	quit(1 if failures else 0)

func _test(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _capture(stage: String) -> void:
	for i in range(5):
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "%s%s_%dx%d.png" % [OUT,stage,image.get_width(),image.get_height()]
	_test(image.save_png(path)==OK,path)
	_test(screen.size.x >= screen._page.size.x * screen._page.scale.x and screen.size.y >= screen._page.size.y * screen._page.scale.y,"Размер экрана")
	for card in screen._spell_hand._cards:
		_test(screen._spell_hand.get_global_rect().grow(1).encloses(card.get_global_rect()),"Граница карты")

func _mouse(at: Vector2, click: int, delta := Vector2.ZERO) -> void:
	if click == 0:
		var motion := InputEventMouseMotion.new()
		motion.position = at
		motion.global_position = at
		motion.relative = delta
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT if delta != Vector2.ZERO else 0
		root.push_input(motion,true)
	else:
		var button := InputEventMouseButton.new()
		button.position = at
		button.global_position = at
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = click > 0
		button.button_mask = MOUSE_BUTTON_MASK_LEFT if click > 0 else 0
		root.push_input(button,true)

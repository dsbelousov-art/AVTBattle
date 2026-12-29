extends SceneTree

var OUT := OS.get_environment("AVT_PREVIEW_DIR") if OS.has_environment("AVT_PREVIEW_DIR") else "res://docs/forge/stage4/"
var screen: Node
var failures := 0
var layout: Array[Rect2] = []

func _initialize() -> void:
	call_deferred("_render")

func _render() -> void:
	var state := root.get_node("RunState")
	_check_cutouts()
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
		screen._army_save.save_path = "user://campaign_preview_%d.json" % OS.get_process_id()
		root.add_child(screen)
		await _capture("difficulty")
		var choice: Vector2 = screen._difficulty_buttons[1].get_global_rect().get_center()
		_mouse(choice,0)
		_mouse(choice,1)
		_mouse(choice,-1)
		_test(screen._phase == "muster" and state.difficulty == 1,"Выбор сложности на поле")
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
		_check_spells()
		screen._audio.stop_effects()
		DirAccess.remove_absolute(ProjectSettings.globalize_path(screen._army_save.save_path))
		screen.queue_free()
		await process_frame
	await create_timer(0.25).timeout
	print("Проверка экрана кампании. Ошибок: ",failures)
	quit(1 if failures else 0)

func _test(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _check_cutouts() -> void:
	var gates = preload("res://src/ui/strongholds/gates.gd")
	var trim = preload("res://src/ui/strongholds/battle_trim.gd")
	var atlas: Image = trim.SHEET.get_image()
	for key in gates.PARTS:
		if key in ["heal","back","meteor","wall"]:
			continue
		_check_corners(atlas,key,gates.PARTS[key])
	for key in ["button","phase","current","joint","spell","studs","divider","chain","cabinet","landscape"]:
		_check_corners(atlas,key,trim.PARTS[key][0])
	for key in ["spell","landscape","cabinet"]:
		var rect := Rect2i(trim.PARTS[key][0])
		var point := rect.get_center()
		if key == "cabinet":
			point.y = rect.position.y + 216 # Между стойками ниже Ткача.
		_test(atlas.get_pixelv(point).a == 0,"Непрозрачный центр рамки " + key)
	var cabinet := Rect2i(trim.PARTS["cabinet"][0])
	for y in [181,216,251,277,286]:
		for x in [17,28,32,40]:
			var left := atlas.get_pixelv(cabinet.position + Vector2i(x,y))
			var right := atlas.get_pixelv(cabinet.position + Vector2i(cabinet.size.x-1-x,y))
			_test(left.a == right.a and (left.a == 0 or left == right),"Симметрия стоек Врат")
		_test(atlas.get_pixelv(cabinet.position+Vector2i(40,y)).a == 0,"Заливка рядом со стойкой")

func _check_corners(atlas: Image, key: String, region: Rect2) -> void:
	var rect := Rect2i(region)
	for x in [rect.position.x,rect.end.x-1]:
		for y in [rect.position.y,rect.end.y-1]:
			_test(atlas.get_pixel(x,y).a == 0,"Непрозрачный угол " + key)

func _check_spells() -> void:
	var card: SpellCard = screen._spell_hand._cards[0]
	var back := preload("res://src/ui/strongholds/tarot.gd").texture("",true)
	for id in BalanceData.get_data().spells:
		card.setup({"id":id},0,true,5,true)
		var art := card.art.texture as AtlasTexture
		_test(art.atlas != back.atlas or art.region != back.region,"Нет иллюстрации для " + id)
		_test(not card.caption.get_rect().intersects(card.summary.get_rect()),"Наложение текста " + id)
		for label in [card.caption, card.summary]:
			_test(Rect2(Vector2.ZERO,card.size).encloses(label.get_rect()),"Текст за границей " + id)
			_test(label.get_visible_line_count() == label.get_line_count(),"Обрезан текст " + id)

func _capture(stage: String) -> void:
	for i in range(5):
		await process_frame
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	var path := "%s%s_%dx%d.png" % [OUT,stage,image.get_width(),image.get_height()]
	_test(image.save_png(path)==OK,path)
	_test(screen.size.x >= screen._page.size.x * screen._page.scale.x and screen.size.y >= screen._page.size.y * screen._page.scale.y,"Размер экрана")
	var cabinet: Rect2 = screen._cabinet.get_global_rect()
	_test(screen.get_global_rect().grow(1).encloses(cabinet),"Границы Врат · " + stage)
	_test(not cabinet.intersects(screen._field.get_global_rect()),"Врата перекрывают поле · " + stage)
	var hood: Vector2 = screen._cabinet.get_global_transform() * Vector2(165,9)
	var rim: Vector2 = screen._field.get_parent().get_global_transform() * Vector2(0,5)
	var gear: Control = screen._hud._tools.get_child(1)
	_test(absf(gear.get_global_rect().get_center().x-hood.x) <= 1.5,"Центр настроек · " + stage)
	_test(absf(rim.y-hood.y) <= 1.0,"Верхний кант · " + stage)
	var bag: Button = screen._backpack_button
	var panel: Control = bag.get_parent().get_parent()
	var action: Rect2 = screen._actions.get_global_rect()
	var frame := panel.get_global_rect()
	_test(bag.is_visible_in_tree() and bag.disabled == (stage not in ["difficulty","muster"]),"Доступность рюкзака · " + stage)
	for item in [bag,screen._hud._wave,screen._hud._gold,screen._hud._chest]:
		_test(frame.encloses(item.get_global_rect()),"Общая рамка волны · " + stage)
	_test(is_equal_approx(frame.position.x,action.position.x) and is_equal_approx(frame.size.x,action.size.x),"Ширина кнопок · " + stage)
	_test(absf(frame.get_center().x-cabinet.get_center().x) < 1,"Отступы рамки волны · " + stage)
	_test(screen._levels.visible == (stage == "difficulty"),"Панель сложности · " + stage)
	_test(screen._hud._price.visible == (stage == "spin"),"Цена у баланса · " + stage)
	_test(not screen._hud._reward.text.contains("+"),"Награда без плюса")
	_test(screen._continue_button.visible == (stage == "result"),"Продолжение после боя")
	_test(screen._fight_button.visible == (stage != "result"),"Кнопка боя · " + stage)
	var fixed: Array[Rect2] = [frame,action]
	for item in [screen._drum,screen._confirm_recruit,screen._redraw_buttons[0],screen._runes[0],bag]:
		_test(item.is_visible_in_tree(),"Видимость Врат · " + stage)
		fixed.append(item.get_global_rect())
	if stage == "difficulty":
		layout = fixed
		_test(screen._levels.get_global_rect().end.y < screen._field.get_global_rect().position.y,"Выбор сложности над отрядами")
	else:
		_test(fixed == layout,"Смещение Врат · " + stage)
	if stage in ["muster","spin"]:
		var redraw: Rect2 = screen._redraw_buttons[0].get_global_rect()
		var last: Rect2 = screen._redraw_buttons[2].get_global_rect()
		var scale_x := cabinet.size.x / 316.0
		var gap_left := (redraw.position.x-cabinet.position.x)/scale_x - 32
		var gap_right := (cabinet.end.x-last.end.x)/scale_x - 32
		_test(minf(gap_left,gap_right) >= 3 and absf(gap_left-gap_right) < 0.1,"Отступы от заклёпок · " + stage)
		_test(screen._drum.get_global_rect().end.y <= redraw.position.y,"Перекрутка под барабанами")
		_test(redraw.end.y <= screen._runes[0].get_global_rect().position.y,"Амулеты под перекруткой")
		_test(screen._backpack_button.get_global_rect().end.y <= screen._fight_button.get_global_rect().position.y,"Рюкзак над началом боя")
	for card in screen._spell_hand._cards:
		_test(screen._spell_hand.get_global_rect().grow(1).encloses(card.get_global_rect()),"Граница карты")
		for label in [card.caption, card.summary]:
			_test(Rect2(Vector2.ZERO,card.size).grow(1).encloses(label.get_rect()),"Текст внутри карты · " + label.text)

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

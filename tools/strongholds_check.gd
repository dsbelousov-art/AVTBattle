extends SceneTree

var issues := 0

func _initialize() -> void:
	call_deferred("_test")

func _check(ok: bool, message: String) -> void:
	if not ok:
		issues += 1
		push_error(message)

func _bounds(node: Node, rect: Rect2) -> void:
	if node is Control:
		_check(rect.grow(1).encloses(node.get_global_rect()),"Выход за край: %s %s" % [node.get_path(), node.get_global_rect()])
		if node is Label and node.get_parent() is Button:
			_check(node.get_visible_line_count() == node.get_line_count(),"Обрезано: "+node.text)
			_check(node.get_parent().get_global_rect().encloses(node.get_global_rect()),"Текст карты: "+node.text)
	for child in node.get_children():
		_bounds(child,rect)

func _test() -> void:
	var scene = load("res://scenes/strongholds_gallery.tscn").instantiate()
	if not scene or not scene.has_method("show_section"):
		quit(1)
		return
	var view := SubViewport.new()
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.size = Vector2i(1280,720)
	root.add_child(view)
	view.add_child(scene)
	var output := "res://docs/forge/stage3/"
	var render := OS.get_cmdline_user_args().has("--render") and DisplayServer.get_name() != "headless"
	var data := BalanceData.get_data()
	for key in data.spells:
		_check(scene.book.has(key),"Нет заклинания "+key)
	var sheets = preload("res://src/ui/strongholds/atlas.gd").SHEETS
	for pair in [[data.meta.upgrades,"meta_"],[data.loot.affixes,"stat_"],[data.loot.rarities,"rarity_"]]:
		for id in pair[0]:
			_check(sheets.badges.ids.has(pair[1]+id),"Нет значка "+id)
	for id in data.spells:
		_check(preload("res://src/ui/strongholds/card.gd").SHORT_TEXT.has(id),"Нет краткого текста "+id)
	for size in [Vector2i(1280,720),Vector2i(1360,1080),Vector2i(1920,1080)]:
		view.size = size
		for tab in range(3):
			scene.show_section(tab)
			await process_frame
			await process_frame
			_bounds(scene,Rect2(Vector2.ZERO,Vector2(size)))
			if render:
				await RenderingServer.frame_post_draw
				var file := "%s%s_%dx%d.png" % [output,["kit","book","icons"][tab],size.x,size.y]
				_check(view.get_texture().get_image().save_png(file)==OK,file)
	scene.show_section(0)
	for n in range(3,6):
		_check(scene.hand.filter(func(c): return not c.spell_id.is_empty()).size()==n,"Размер руки")
		scene._capacity()
	for page in range(ceili(scene.book.size()/5.0)):
		scene.page = page
		scene.show_section(1)
		await process_frame
		_bounds(scene,Rect2(Vector2.ZERO,Vector2(view.size)))
	scene.page = 0
	scene.show_section(1)
	await process_frame
	var first = scene.hand[0]
	var start: Vector2 = first.get_global_rect().get_center()
	var finish: Vector2 = scene.status.get_global_rect().get_center()
	_mouse(view,start,0)
	await create_timer(0.20).timeout
	_check(first.scale.x > 1.05, "Увеличение карты")
	_mouse(view,start,1)
	_mouse(view,start+Vector2(0,30),0,Vector2(0,30))
	await process_frame
	_check(first._drag_active,"Начало перетаскивания")
	_mouse(view,finish,0,finish-start-Vector2(0,30))
	await process_frame
	_mouse(view,finish,-1)
	await process_frame
	_check(not first._drag_active,"Завершение перетаскивания")
	_check(scene.hand[0].disabled,"Применение по области")
	scene.hand[3].pressed.emit()
	_check(scene.hand[3].disabled and scene.hand[4].disabled,"Мгновенные и пассивные карты")
	view.queue_free()
	await process_frame
	print("Проверка комплекта. Ошибок: ",issues)
	quit(1 if issues else 0)

func _mouse(view: SubViewport, at: Vector2, click: int, delta := Vector2.ZERO) -> void:
	if click == 0:
		var motion := InputEventMouseMotion.new()
		motion.position = at
		motion.global_position = at
		motion.relative = delta
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT if delta != Vector2.ZERO else 0
		view.push_input(motion,true)
	else:
		var button := InputEventMouseButton.new()
		button.position = at
		button.global_position = at
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = click > 0
		button.button_mask = MOUSE_BUTTON_MASK_LEFT if click > 0 else 0
		view.push_input(button,true)

extends Control

var _status: Label
var _starting_ribbon_editor: StartingRibbonEditor
var _unit_editor: UnitEditor
var _backpack_confirm: ConfirmationDialog

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()

func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = UITheme.BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	margin.add_child(page)
	page.add_child(UITheme.label("НАСТРОЙКА БАЛАНСА", 28, UITheme.GOLD))
	var subtitle := UITheme.label("Текущие значения применяются сразу и используются в следующем забеге.", 14, UITheme.MUTED)
	page.add_child(subtitle)
	var units_button := UITheme.button("РЕДАКТОР ЮНИТОВ  •  ИЗОБРАЖЕНИЯ, ИМЕНА, ХАРАКТЕРИСТИКИ", UITheme.GOLD)
	units_button.custom_minimum_size.y = 42
	units_button.pressed.connect(_open_unit_editor)
	page.add_child(units_button)
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(tabs)
	_build_battle_tab(_make_tab(tabs, "Бой"))
	_build_economy_tab(_make_tab(tabs, "Экономика"))
	_build_starting_ribbon_tab(_make_tab(tabs, "Стартовая лента"))
	_build_runs_tab(_make_tab(tabs, "Забеги"))
	_build_progression_tab(_make_tab(tabs, "Прогрессия"))
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	page.add_child(buttons)
	var reset := UITheme.button("СБРОСИТЬ", UITheme.RED)
	reset.custom_minimum_size.x = 180
	reset.pressed.connect(_reset)
	buttons.add_child(reset)
	var reset_backpack := UITheme.button("СБРОСИТЬ РЮКЗАК", UITheme.RED)
	reset_backpack.custom_minimum_size.x = 200
	reset_backpack.pressed.connect(_ask_reset_backpack)
	buttons.add_child(reset_backpack)
	var save := UITheme.button("СОХРАНИТЬ В JSON", UITheme.BLUE)
	save.custom_minimum_size.x = 220
	save.pressed.connect(_save)
	buttons.add_child(save)
	var treasury := UITheme.button("КАЗНА ОТРЯДА", UITheme.GOLD)
	treasury.custom_minimum_size.x = 170
	treasury.pressed.connect(func() -> void: GameState.show_meta())
	buttons.add_child(treasury)
	_status = UITheme.label("Изменения применяются автоматически", 13, UITheme.MUTED)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	buttons.add_child(_status)
	var start := UITheme.button("НАЧАТЬ КАМПАНИЮ  →", UITheme.GREEN)
	start.custom_minimum_size = Vector2(300, 54)
	start.pressed.connect(func() -> void: GameState.start_configured_run())
	buttons.add_child(start)
	_backpack_confirm = ConfirmationDialog.new()
	_backpack_confirm.title = "Сброс рюкзака"
	_backpack_confirm.ok_button_text = "Удалить предметы"
	_backpack_confirm.cancel_button_text = "Отмена"
	_backpack_confirm.confirmed.connect(_reset_backpack)
	add_child(_backpack_confirm)

func _make_tab(tabs: TabContainer, title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	scroll.add_child(content)
	return content

func _build_battle_tab(parent: VBoxContainer) -> void:
	_add_heading(parent, "ОБЩИЕ ПАРАМЕТРЫ БОЯ")
	var general := _make_grid(parent)
	_add_number(general, "Скорость боя (1 = обычная)", ["battle", "time_scale"], 0.1, 2.0, 0.05)
	_add_number(general, "Скорость при выборе цели заклинания", ["battle", "spell_targeting_time_scale"], 0.05, 1.0, 0.05)
	_add_number(general, "Лимит боя, сек", ["battle", "max_seconds"], 5.0, 300.0, 1.0)
	_add_number(general, "Дистанция Стрелка за танком", ["battle", "archer_backline_distance"], 0.0, 500.0, 1.0)
	_add_number(general, "Радиус столкновения", ["battle", "collision_radius"], 1.0, 100.0, 1.0)
	_add_number(general, "Радиус столкновения боссов", ["battle", "boss_collision_radius"], 1.0, 150.0, 1.0)
	var units_hint := UITheme.label("Названия, изображения, характеристики и комментарии юнитов настраиваются в отдельном редакторе — кнопка над вкладками.", 13, UITheme.MUTED)
	units_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(units_hint)

func _build_economy_tab(parent: VBoxContainer) -> void:
	_add_heading(parent, "ПРИЗЫВЫ И ЗОЛОТО")
	var musters := _make_grid(parent)
	_add_number(musters, "Стартовое золото", ["run", "starting_gold"], 0.0, 1000000.0, 1.0)
	var costs: Array = BalanceData.read_value(["run", "muster_costs"])
	for index in range(costs.size()):
		_add_number(musters, "Стоимость призыва %d" % (index + 1), ["run", "muster_costs", index], 0.0, 1000000.0, 1.0)
	_add_number(musters, "Множитель всех наград", ["run", "reward_multiplier"], 0.0, 20.0, 0.1)
	_add_number(musters, "Награда без вызова", ["run", "free_reward_multiplier"], 0.0, 5.0, 0.05)
	_add_number(musters, "Золото за линию", ["symbols", "gold", "amount"], 0.0, 10000.0, 1.0)
	_add_number(musters, "Заряд урона за линию", ["symbols", "charge", "amount"], 0.0, 10.0, 0.05)
	_add_heading(parent, "ЛУТ")
	var loot := _make_grid(parent)
	_add_number(loot, "Вероятность лута с обычного врага (0–1)", ["loot", "regular_drop_chance"], 0.0, 1.0, 0.01)
	_add_number(loot, "Вероятность дополнительного лута босса (0–1)", ["loot", "boss_extra_chance"], 0.0, 1.0, 0.01)
	_add_number(loot, "Дополнительных бросков лута босса", ["loot", "boss_extra_rolls"], 0.0, 10.0, 1.0)
	_add_heading(parent, "ЗАПОЛНЕНИЕ ЛЕНТЫ И МАГАЗИН")
	var shop := _make_grid(parent)
	for symbol_id in BalanceData.read_value(["shop", "symbol_prices"]):
		var symbol_name: String = BalanceData.read_value(["symbols", symbol_id, "name"])
		_add_number(shop, symbol_name, ["shop", "symbol_prices", symbol_id], 0.0, 100000.0, 1.0)
	_add_number(shop, "Базовая стоимость удаления", ["shop", "remove_base"], 0.0, 100000.0, 1.0)
	_add_number(shop, "Рост стоимости удаления", ["shop", "remove_step"], 0.0, 100000.0, 1.0)
	_add_number(shop, "Обновление предложений", ["shop", "refresh_cost"], 0.0, 100000.0, 1.0)
	_add_heading(parent, "ВЫЗОВЫ")
	var challenges := _make_grid(parent)
	for index in range(BalanceData.read_value(["challenges"]).size()):
		_add_number(challenges, "Вызов %d: взнос" % (index + 1), ["challenges", index, "fee"], 0.0, 1000000.0, 1.0)
		_add_number(challenges, "Вызов %d: множитель" % (index + 1), ["challenges", index, "multiplier"], 1.0, 100.0, 1.0)
		_add_number(challenges, "Вызов %d: сила врагов" % (index + 1), ["challenges", index, "enemy_power"], 1.0, 3.0, 0.01)
	_add_heading(parent, "БАЗОВЫЕ НАГРАДЫ ЗА ВОЛНЫ")
	var rewards := _make_grid(parent)
	for index in range(BalanceData.read_value(["waves"]).size()):
		_add_number(rewards, "Волна %d" % (index + 1), ["waves", index, "reward"], 0.0, 1000000.0, 1.0)

func _build_starting_ribbon_tab(parent: VBoxContainer) -> void:
	_starting_ribbon_editor = StartingRibbonEditor.new()
	_starting_ribbon_editor.changed.connect(func(message: String) -> void: _status.text = message)
	parent.add_child(_starting_ribbon_editor)

func _build_runs_tab(parent: VBoxContainer) -> void:
	_add_heading(parent, "СТРУКТУРА КАМПАНИИ")
	var campaign := _make_grid(parent)
	_add_number(campaign, "Волн в кампании", ["campaign", "waves"], 1.0, 30.0, 1.0)
	_add_number(campaign, "Волн на один уровень врагов", ["campaign", "enemy_level_step"], 1.0, 10.0, 1.0)
	_add_number(campaign, "Скачок уровня врагов с волны", ["campaign", "late_level_wave"], 0.0, 30.0, 1.0)
	_add_number(campaign, "Бонус уровней на поздних волнах", ["campaign", "late_level_bonus"], 0.0, 10.0, 1.0)
	_add_number(campaign, "Целевая длина кампании, минут от", ["campaign", "target_minutes", 0], 1.0, 120.0, 1.0)
	_add_number(campaign, "Целевая длина кампании, минут до", ["campaign", "target_minutes", 1], 1.0, 180.0, 1.0)
	var campaign_hint := UITheme.label("Боссы кампании задаются в campaign.boss_waves: волны 5, 10 и 15. С волны late_level_wave враги получают late_level_bonus уровней — это поздний скачок сложности. Рост сложности между забегами больше не используется — вся кампания идёт одним походом.", 13, UITheme.MUTED)
	campaign_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(campaign_hint)
	_add_heading(parent, "ПАРАМЕТРЫ КАМПАНИИ")
	var run := _make_grid(parent)
	_add_number(run, "Призывов на волну", ["run", "musters_per_wave"], 1.0, 3.0, 1.0)
	_add_number(run, "Минимальный размер ленты", ["run", "min_ribbon_size"], 1.0, 50.0, 1.0)
	_add_number(run, "Максимальный размер ленты", ["run", "max_ribbon_size"], 6.0, 100.0, 1.0)

func _build_progression_tab(parent: VBoxContainer) -> void:
	_add_heading(parent, "ОПЫТ И УРОВНИ")
	var progression := _make_grid(parent)
	_add_number(progression, "Базовый опыт для уровня", ["progression", "xp_base"], 1.0, 1000000.0, 1.0)
	_add_number(progression, "Рост требования опыта", ["progression", "xp_step"], 0.0, 1000000.0, 1.0)
	_add_number(progression, "Множитель получаемого опыта", ["progression", "xp_gain_multiplier"], 0.0, 10.0, 0.05)
	_add_number(progression, "Рост здоровья за уровень", ["progression", "hp_growth"], 0.0, 5.0, 0.01)
	_add_number(progression, "Рост урона за уровень", ["progression", "damage_growth"], 0.0, 5.0, 0.01)
	_add_number(progression, "Рост скорости атаки за уровень", ["progression", "attack_speed_growth"], 0.0, 2.0, 0.01)
	_add_number(progression, "Рост передвижения за уровень", ["progression", "speed_growth"], 0.0, 2.0, 0.01)

func _add_heading(parent: VBoxContainer, text: String) -> void:
	parent.add_child(UITheme.label(text, 15, UITheme.GOLD))

func _make_grid(parent: VBoxContainer) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 8)
	parent.add_child(grid)
	return grid

func _add_number(grid: GridContainer, title: String, path: Array, minimum: float, maximum: float, step: float) -> void:
	var label := UITheme.label(title, 14)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(label)
	var input := SpinBox.new()
	input.custom_minimum_size.x = 190
	input.min_value = minimum
	input.max_value = maximum
	input.step = step
	input.value = float(BalanceData.read_value(path))
	grid.add_child(input)
	input.value_changed.connect(func(value: float) -> void:
		BalanceData.write_value(path, roundi(value) if is_equal_approx(step, 1.0) else value)
		_status.text = "Изменено: %s" % title
	)

func _open_unit_editor() -> void:
	if _unit_editor != null:
		return
	_unit_editor = UnitEditor.new()
	_unit_editor.saved.connect(func() -> void:
		_status.text = "Юниты сохранены в JSON и CSV"
		_starting_ribbon_editor.reload()
	)
	_unit_editor.tree_exiting.connect(func() -> void: _unit_editor = null)
	add_child(_unit_editor)
	_unit_editor.popup_centered(Vector2i(1200, 740))

func _ask_reset_backpack() -> void:
	var count := maxi(GameState.meta_save.load_backpack().size(), RunState.backpack.size())
	if count == 0:
		_status.text = "Рюкзак уже пуст"
		return
	_backpack_confirm.dialog_text = "Предметов в рюкзаке: %d.\nУдалить их? Надетая экипировка и армия сохранятся. Действие нельзя отменить." % count
	_backpack_confirm.popup_centered(Vector2i(560, 190))

func _reset_backpack() -> void:
	if not GameState.meta_save.reset_backpack():
		_status.text = "Не удалось сохранить пустой рюкзак"
		return
	RunState.backpack.clear()
	_status.text = "Рюкзак очищен; экипировка на юнитах сохранена"

func _reset() -> void:
	BalanceData.reset_to_defaults()
	get_tree().call_deferred("change_scene_to_file", "res://scenes/screens/balance_screen.tscn")

func _save() -> void:
	if BalanceData.save_to_disk():
		_status.text = "Сохранено в data/balance.json"
	else:
		_status.text = "Не удалось сохранить файл"

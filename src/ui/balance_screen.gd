extends Control

const COMMON_FIELDS := [
	{"label": "Здоровье", "key": "hp", "min": 1.0, "max": 1000000.0, "step": 1.0},
	{"label": "Урон", "key": "damage", "min": 0.0, "max": 100000.0, "step": 0.1},
	{"label": "Атак в секунду", "key": "attacks_per_second", "min": 0.05, "max": 20.0, "step": 0.05},
	{"label": "Дальность атаки", "key": "range", "min": 1.0, "max": 2000.0, "step": 1.0},
	{"label": "Скорость передвижения", "key": "speed", "min": 0.0, "max": 2000.0, "step": 1.0}
]
const OPTIONAL_FIELDS := [
	{"label": "Лечение в секунду", "key": "heal_per_second", "min": 0.0, "max": 10000.0, "step": 0.5},
	{"label": "Броня", "key": "armor", "min": 0.0, "max": 0.95, "step": 0.01},
	{"label": "Опыт за убийство", "key": "xp_reward", "min": 0.0, "max": 10000.0, "step": 1.0},
	{"label": "Урон по области", "key": "aoe_damage", "min": 0.0, "max": 100000.0, "step": 1.0},
	{"label": "Интервал удара по области, сек", "key": "aoe_interval", "min": 0.1, "max": 120.0, "step": 0.1},
	{"label": "Радиус удара по области", "key": "aoe_radius", "min": 1.0, "max": 2000.0, "step": 1.0},
	{"label": "Интервал призыва, сек", "key": "summon_interval", "min": 0.1, "max": 120.0, "step": 0.1},
	{"label": "Количество призываемых", "key": "summon_count", "min": 0.0, "max": 100.0, "step": 1.0},
	{"label": "Порог ярости", "key": "enrage_threshold", "min": 0.0, "max": 1.0, "step": 0.05},
	{"label": "Скорость атаки в ярости", "key": "enrage_attack_speed", "min": 0.1, "max": 10.0, "step": 0.1}
]

var _status: Label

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
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(tabs)
	_build_battle_tab(_make_tab(tabs, "Бой"))
	_build_economy_tab(_make_tab(tabs, "Экономика"))
	_build_runs_tab(_make_tab(tabs, "Забеги"))
	_build_progression_tab(_make_tab(tabs, "Прогрессия"))
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	page.add_child(buttons)
	var reset := UITheme.button("СБРОСИТЬ", UITheme.RED)
	reset.custom_minimum_size.x = 180
	reset.pressed.connect(_reset)
	buttons.add_child(reset)
	var save := UITheme.button("СОХРАНИТЬ В JSON", UITheme.BLUE)
	save.custom_minimum_size.x = 220
	save.pressed.connect(_save)
	buttons.add_child(save)
	_status = UITheme.label("Изменения применяются автоматически", 13, UITheme.MUTED)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	buttons.add_child(_status)
	var start := UITheme.button("НАЧАТЬ НОВЫЙ ЗАБЕГ  →", UITheme.GREEN)
	start.custom_minimum_size = Vector2(300, 54)
	start.pressed.connect(func() -> void: GameState.start_configured_run())
	buttons.add_child(start)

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
	_add_number(general, "Коэффициент количества врагов", ["run_scaling", "enemy_count_multiplier"], 0.0, 20.0, 0.1)
	_add_number(general, "Доля дополнительных вражеских Стрелков", ["battle", "ranged_enemy_ratio"], 0.0, 5.0, 0.05)
	_add_number(general, "Лимит боя, сек", ["battle", "max_seconds"], 5.0, 300.0, 1.0)
	_add_number(general, "Дистанция Стрелка за танком", ["battle", "archer_backline_distance"], 0.0, 500.0, 1.0)
	_add_number(general, "Радиус столкновения", ["battle", "collision_radius"], 1.0, 100.0, 1.0)
	_add_number(general, "Радиус столкновения боссов", ["battle", "boss_collision_radius"], 1.0, 150.0, 1.0)
	_add_heading(parent, "СОЮЗНЫЕ ЮНИТЫ")
	_build_unit_table(parent, "allies")
	_add_heading(parent, "ВРАЖЕСКИЕ ЮНИТЫ")
	_build_unit_table(parent, "enemies")

func _build_economy_tab(parent: VBoxContainer) -> void:
	_add_heading(parent, "КРУТКИ И ЗОЛОТО")
	var spins := _make_grid(parent)
	_add_number(spins, "Стартовое золото", ["run", "starting_gold"], 0.0, 1000000.0, 1.0)
	var costs: Array = BalanceData.read_value(["run", "spin_costs"])
	for index in range(costs.size()):
		_add_number(spins, "Стоимость спина %d" % (index + 1), ["run", "spin_costs", index], 0.0, 1000000.0, 1.0)
	_add_number(spins, "Множитель всех наград", ["run", "reward_multiplier"], 0.0, 20.0, 0.1)
	_add_number(spins, "Награда без ставки", ["run", "free_reward_multiplier"], 0.0, 5.0, 0.05)
	_add_number(spins, "Золото за линию", ["symbols", "gold", "amount"], 0.0, 10000.0, 1.0)
	_add_number(spins, "Заряд урона за линию", ["symbols", "charge", "amount"], 0.0, 10.0, 0.05)
	_add_heading(parent, "ЗАПОЛНЕНИЕ БАРАБАНА И МАГАЗИН")
	var shop := _make_grid(parent)
	for symbol_id in BalanceData.read_value(["shop", "symbol_prices"]):
		var symbol_name: String = BalanceData.read_value(["symbols", symbol_id, "name"])
		_add_number(shop, symbol_name, ["shop", "symbol_prices", symbol_id], 0.0, 100000.0, 1.0)
	_add_number(shop, "Базовая стоимость удаления", ["shop", "remove_base"], 0.0, 100000.0, 1.0)
	_add_number(shop, "Рост стоимости удаления", ["shop", "remove_step"], 0.0, 100000.0, 1.0)
	_add_number(shop, "Обновление предложений", ["shop", "reroll"], 0.0, 100000.0, 1.0)
	_add_heading(parent, "СТАВКИ")
	var bets := _make_grid(parent)
	for index in range(BalanceData.read_value(["bets"]).size()):
		_add_number(bets, "Ставка %d: залог" % (index + 1), ["bets", index, "stake"], 0.0, 1000000.0, 1.0)
		_add_number(bets, "Ставка %d: множитель" % (index + 1), ["bets", index, "multiplier"], 1.0, 100.0, 1.0)
	_add_heading(parent, "БАЗОВЫЕ НАГРАДЫ ЗА ВОЛНЫ")
	var rewards := _make_grid(parent)
	for index in range(BalanceData.read_value(["waves"]).size()):
		_add_number(rewards, "Волна %d" % (index + 1), ["waves", index, "reward"], 0.0, 1000000.0, 1.0)

func _build_runs_tab(parent: VBoxContainer) -> void:
	_add_heading(parent, "РОСТ СЛОЖНОСТИ МЕЖДУ ЗАБЕГАМИ")
	var scaling := _make_grid(parent)
	_add_number(scaling, "Дополнительные враги каждого типа за забег", ["run_scaling", "extra_enemies_per_run"], 0.0, 100.0, 1.0)
	_add_number(scaling, "Уровни врагов за забег", ["run_scaling", "enemy_levels_per_run"], 0.0, 100.0, 1.0)
	_add_number(scaling, "Максимум дополнительных врагов", ["run_scaling", "max_extra_enemies"], 0.0, 1000.0, 1.0)
	_add_number(scaling, "Максимальный уровень врагов", ["run_scaling", "max_enemy_level"], 1.0, 1000.0, 1.0)
	_add_heading(parent, "ПАРАМЕТРЫ ЗАБЕГА")
	var run := _make_grid(parent)
	_add_number(run, "Спинов на волну", ["run", "spins_per_wave"], 1.0, 3.0, 1.0)
	_add_number(run, "Минимальный размер ленты", ["run", "min_reel_size"], 1.0, 50.0, 1.0)
	_add_number(run, "Максимальный размер ленты", ["run", "max_reel_size"], 6.0, 100.0, 1.0)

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

func _build_unit_table(parent: VBoxContainer, section: String) -> void:
	var units: Dictionary = BalanceData.read_value([section])
	var fields: Array = COMMON_FIELDS.duplicate()
	for definition in OPTIONAL_FIELDS:
		for unit in units.values():
			if unit.has(definition["key"]):
				fields.append(definition)
				break
	var table := GridContainer.new()
	table.columns = fields.size() + 1
	table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table.add_theme_constant_override("h_separation", 6)
	table.add_theme_constant_override("v_separation", 7)
	parent.add_child(table)
	_add_table_header(table, "Юнит")
	for definition in fields:
		_add_table_header(table, _table_header(definition["key"]))
	for unit_id in units:
		var unit: Dictionary = units[unit_id]
		var name := UITheme.label(unit["name"], 14, UITheme.TEXT)
		name.custom_minimum_size.x = 110
		table.add_child(name)
		for definition in fields:
			if unit.has(definition["key"]):
				_add_table_number(table, unit["name"], definition, [section, unit_id, definition["key"]])
			else:
				table.add_child(UITheme.label("—", 14, UITheme.MUTED))

func _table_header(key: String) -> String:
	var headers := {
		"hp": "HP", "damage": "Урон", "attacks_per_second": "Атак/сек", "range": "Дальность", "speed": "Скорость",
		"heal_per_second": "Леч./сек", "armor": "Броня", "xp_reward": "XP",
		"aoe_damage": "AoE урон", "aoe_interval": "AoE сек", "aoe_radius": "AoE радиус",
		"summon_interval": "Призыв сек", "summon_count": "Призыв кол.",
		"enrage_threshold": "Порог ярости", "enrage_attack_speed": "Ярость атаки"
	}
	return headers.get(key, key)

func _add_table_header(table: GridContainer, text: String) -> void:
	var label := UITheme.label(text, 12, UITheme.MUTED)
	label.custom_minimum_size.x = 105
	label.tooltip_text = text
	table.add_child(label)

func _add_table_number(table: GridContainer, unit_name: String, definition: Dictionary, path: Array) -> void:
	var input := SpinBox.new()
	input.custom_minimum_size.x = 105
	input.min_value = definition["min"]
	input.max_value = definition["max"]
	input.step = definition["step"]
	input.value = float(BalanceData.read_value(path))
	input.tooltip_text = "%s: %s" % [unit_name, definition["label"]]
	table.add_child(input)
	input.value_changed.connect(func(value: float) -> void:
		var step := float(definition["step"])
		BalanceData.write_value(path, roundi(value) if is_equal_approx(step, 1.0) else value)
		_status.text = "%s: %s" % [unit_name, definition["label"]]
	)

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

func _reset() -> void:
	BalanceData.reset_to_defaults()
	get_tree().call_deferred("change_scene_to_file", "res://scenes/screens/balance_screen.tscn")

func _save() -> void:
	if BalanceData.save_to_disk():
		_status.text = "Сохранено в data/balance.json"
	else:
		_status.text = "Не удалось сохранить файл"

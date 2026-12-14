class_name UnitEditor
extends Window

signal saved

const COMMON_FIELDS := [
	{"label": "Здоровье", "key": "hp", "min": 1.0, "max": 1000000.0, "step": 1.0},
	{"label": "Урон", "key": "damage", "min": 0.0, "max": 100000.0, "step": 0.1},
	{"label": "Атак/сек", "key": "attacks_per_second", "min": 0.05, "max": 20.0, "step": 0.05},
	{"label": "Дальность", "key": "range", "min": 1.0, "max": 2000.0, "step": 1.0},
	{"label": "Скорость", "key": "speed", "min": 0.0, "max": 2000.0, "step": 1.0}
]
const OPTIONAL_FIELDS := [
	{"label": "Лечение/сек", "key": "heal_per_second", "min": 0.0, "max": 10000.0, "step": 0.5},
	{"label": "Броня", "key": "armor", "min": 0.0, "max": 0.95, "step": 0.01},
	{"label": "Опыт", "key": "xp_reward", "min": 0.0, "max": 10000.0, "step": 1.0},
	{"label": "AoE урон", "key": "aoe_damage", "min": 0.0, "max": 100000.0, "step": 1.0},
	{"label": "AoE интервал", "key": "aoe_interval", "min": 0.0, "max": 120.0, "step": 0.1},
	{"label": "AoE радиус", "key": "aoe_radius", "min": 0.0, "max": 2000.0, "step": 1.0},
	{"label": "Призыв интервал", "key": "summon_interval", "min": 0.0, "max": 120.0, "step": 0.1},
	{"label": "Призыв количество", "key": "summon_count", "min": 0.0, "max": 100.0, "step": 1.0},
	{"label": "Порог ярости", "key": "enrage_threshold", "min": 0.0, "max": 1.0, "step": 0.05},
	{"label": "Атака в ярости", "key": "enrage_attack_speed", "min": 0.0, "max": 10.0, "step": 0.1}
]

var _tables: VBoxContainer
var _status: Label
var _side: OptionButton
var _dirty: bool = false

func _ready() -> void:
	title = "Редактор юнитов"
	exclusive = true
	close_requested.connect(_close)
	_build()

func _build() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	margin.add_child(page)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	page.add_child(header)
	var heading := UITheme.label("ЮНИТЫ И ХАРАКТЕРИСТИКИ", 23, UITheme.GOLD)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	_side = OptionButton.new()
	_side.add_item("Дружественный", 0)
	_side.add_item("Вражеский", 1)
	_side.custom_minimum_size = Vector2(170, 42)
	header.add_child(_side)
	var create := UITheme.button("+ СОЗДАТЬ ЮНИТА", UITheme.GREEN)
	create.pressed.connect(func() -> void: create_unit("allies" if _side.selected == 0 else "enemies"))
	header.add_child(create)
	var hint := UITheme.label("Перетащите портрет на другого юнита, чтобы обменять изображения. Перетащите ассет из нижней палитры на портрет, чтобы заменить его.", 13, UITheme.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(hint)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_child(scroll)
	_tables = VBoxContainer.new()
	_tables.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tables.add_theme_constant_override("separation", 10)
	scroll.add_child(_tables)
	_rebuild_tables()
	page.add_child(UITheme.label("ПАЛИТРА ИЗОБРАЖЕНИЙ  •  перетаскивайте на портрет нужного юнита", 13, UITheme.GOLD))
	var asset_tabs := TabContainer.new()
	asset_tabs.custom_minimum_size.y = 218
	page.add_child(asset_tabs)
	_add_palette_page(asset_tabs, "Tiny RPG 01  •  17 изображений", UnitArt.ASSET_PACK_01)
	_add_palette_page(asset_tabs, "Tiny RPG 02  •  все 20 моделей", UnitArt.ASSET_PACK_02)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	page.add_child(footer)
	var export_button := UITheme.button("СОХРАНИТЬ JSON + CSV", UITheme.BLUE)
	export_button.pressed.connect(_save)
	footer.add_child(export_button)
	_status = UITheme.label("Изменения применяются сразу; сохраните их для следующих запусков.", 13, UITheme.MUTED)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(_status)
	var close := UITheme.button("ЗАКРЫТЬ", UITheme.GOLD)
	close.pressed.connect(_close)
	footer.add_child(close)

func _add_palette_page(tabs: TabContainer, title_text: String, art_ids: Array) -> void:
	var scroll := ScrollContainer.new()
	scroll.name = title_text
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	var assets := GridContainer.new()
	assets.columns = 10
	assets.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	assets.add_theme_constant_override("h_separation", 5)
	assets.add_theme_constant_override("v_separation", 5)
	scroll.add_child(assets)
	for art_id in art_ids:
		var item := UnitArtButton.new()
		item.art_id = art_id
		item.asset_only = true
		item.show_label = true
		item.custom_minimum_size = Vector2(106, 82)
		assets.add_child(item)

func _rebuild_tables() -> void:
	for child in _tables.get_children():
		_tables.remove_child(child)
		child.queue_free()
	_build_section("allies", "ДРУЖЕСТВЕННЫЕ ЮНИТЫ")
	_build_section("enemies", "ВРАЖЕСКИЕ ЮНИТЫ")

func _build_section(section: String, heading: String) -> void:
	_tables.add_child(UITheme.label(heading + "  •  ПО ВОЗРАСТАНИЮ HP", 16, UITheme.BLUE if section == "allies" else UITheme.RED))
	var grid := GridContainer.new()
	grid.columns = COMMON_FIELDS.size() + OPTIONAL_FIELDS.size() + 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	_tables.add_child(grid)
	_add_header(grid, "Изображение", 100)
	_add_header(grid, "Название / ID", 160)
	for definition in COMMON_FIELDS + OPTIONAL_FIELDS:
		_add_header(grid, definition["label"], 102)
	_add_header(grid, "Комментарий / нужные изменения", 250)
	var units: Dictionary = BalanceData.get_data()[section]
	for unit_id in unit_ids_by_hp(units):
		_build_row(grid, section, str(unit_id), units[unit_id])

static func unit_ids_by_hp(units: Dictionary) -> Array:
	var unit_ids := units.keys()
	unit_ids.sort_custom(func(first: String, second: String) -> bool:
		var first_hp := float(units[first].get("hp", 0.0))
		var second_hp := float(units[second].get("hp", 0.0))
		if is_equal_approx(first_hp, second_hp):
			return first < second
		return first_hp < second_hp
	)
	return unit_ids

func _add_header(parent: GridContainer, text: String, width: float) -> void:
	var label := UITheme.label(text, 12, UITheme.MUTED)
	label.custom_minimum_size.x = width
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)

func _build_row(grid: GridContainer, section: String, unit_id: String, unit: Dictionary) -> void:
	var portrait := UnitArtButton.new()
	portrait.art_id = str(unit.get("texture", unit_id))
	portrait.section = section
	portrait.unit_id = unit_id
	portrait.swap_requested.connect(_swap_art)
	portrait.asset_requested.connect(_assign_art)
	grid.add_child(portrait)
	var identity := VBoxContainer.new()
	identity.add_theme_constant_override("separation", 2)
	grid.add_child(identity)
	var name := LineEdit.new()
	name.text = str(unit.get("name", unit_id))
	name.custom_minimum_size = Vector2(160, 38)
	name.tooltip_text = "Название юнита"
	name.text_changed.connect(func(value: String) -> void:
		BalanceData.write_value([section, unit_id, "name"], value)
		if BalanceData.get_data()["symbols"].has(unit_id):
			BalanceData.write_value(["symbols", unit_id, "name"], value)
		_mark_dirty()
	)
	identity.add_child(name)
	identity.add_child(UITheme.label(unit_id, 11, UITheme.MUTED))
	for definition in COMMON_FIELDS:
		_add_number(grid, section, unit_id, unit, definition, true)
	for definition in OPTIONAL_FIELDS:
		_add_number(grid, section, unit_id, unit, definition, false)
	var comment := TextEdit.new()
	comment.text = str(unit.get("comment", ""))
	comment.placeholder_text = "Что нужно изменить…"
	comment.custom_minimum_size = Vector2(250, 82)
	comment.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	comment.tooltip_text = "Комментарий сохраняется в JSON и CSV"
	comment.text_changed.connect(func() -> void:
		BalanceData.write_value([section, unit_id, "comment"], comment.text)
		_mark_dirty()
	)
	grid.add_child(comment)

func _add_number(grid: GridContainer, section: String, unit_id: String, unit: Dictionary, definition: Dictionary, required: bool) -> void:
	var input := SpinBox.new()
	input.custom_minimum_size = Vector2(102, 38)
	input.min_value = definition["min"]
	input.max_value = definition["max"]
	input.step = definition["step"]
	var key: String = definition["key"]
	var had_value := unit.has(key)
	input.value = float(unit.get(key, 0.0))
	input.tooltip_text = definition["label"] + (" — необязательная характеристика" if not required else "")
	input.value_changed.connect(func(value: float) -> void:
		if required or had_value or not is_zero_approx(value):
			var step := float(definition["step"])
			BalanceData.write_value([section, unit_id, key], roundi(value) if is_equal_approx(step, 1.0) else value)
			_mark_dirty()
	)
	grid.add_child(input)

func _swap_art(source: Dictionary, target: Dictionary) -> void:
	var source_art := str(BalanceData.read_value([source["section"], source["unit_id"]]).get("texture", source["unit_id"]))
	var target_art := str(BalanceData.read_value([target["section"], target["unit_id"]]).get("texture", target["unit_id"]))
	BalanceData.write_value([source["section"], source["unit_id"], "texture"], target_art)
	BalanceData.write_value([target["section"], target["unit_id"], "texture"], source_art)
	_mark_dirty()
	_rebuild_tables()

func _assign_art(art_id: String, section: String, unit_id: String) -> void:
	BalanceData.write_value([section, unit_id, "texture"], art_id)
	_mark_dirty()
	_rebuild_tables()

func create_unit(section: String) -> String:
	var prefix := "new_ally" if section == "allies" else "new_enemy"
	var unit_id := prefix
	var suffix := 2
	while BalanceData.get_data()[section].has(unit_id):
		unit_id = "%s_%d" % [prefix, suffix]
		suffix += 1
	var data: Dictionary = {
		"name": "Новый юнит" if section == "allies" else "Новый враг",
		"hp": 100,
		"damage": 10,
		"attacks_per_second": 1.0,
		"range": 50,
		"speed": 60,
		"color": "#58a6ff" if section == "allies" else "#ef6a6a",
		"short": "Н",
		"texture": "guardian" if section == "allies" else "swarmer",
		"comment": ""
	}
	if section == "allies":
		data["role"] = "Боец"
		data["summonable"] = true
	else:
		data["xp_reward"] = 10
	BalanceData.get_data()[section][unit_id] = data
	if section == "allies":
		BalanceData.get_data()["symbols"][unit_id] = {
			"name": data["name"], "short": data["short"], "effect": "unit", "color": data["color"]
		}
		BalanceData.get_data()["shop"]["symbol_prices"][unit_id] = 25
		BalanceData.get_data()["shop"]["offer_pool"].append(unit_id)
	_mark_dirty()
	_rebuild_tables()
	_status.text = "Создан %s. Настройте характеристики и сохраните." % unit_id
	return unit_id

func _mark_dirty() -> void:
	_dirty = true
	if _status != null:
		_status.text = "Есть несохранённые изменения"

func _save() -> bool:
	for section in ["allies", "enemies"]:
		for unit_id in BalanceData.get_data()[section]:
			var unit: Dictionary = BalanceData.get_data()[section][unit_id]
			if str(unit.get("name", "")).strip_edges().is_empty():
				unit["name"] = "Без имени"
			if section == "allies" and BalanceData.get_data()["symbols"].has(unit_id):
				BalanceData.get_data()["symbols"][unit_id]["name"] = unit["name"]
	if not BalanceData.save_to_disk():
		_status.text = "Не удалось сохранить data/balance.json"
		return false
	if not BalanceData.save_units_csv():
		_status.text = "JSON сохранён, но не удалось экспортировать CSV"
		return false
	_dirty = false
	_status.text = "Сохранено: data/balance.json и data/units.csv"
	saved.emit()
	return true

func _close() -> void:
	if _dirty and not _save():
		return
	hide()
	queue_free()

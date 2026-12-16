class_name StartingRibbonEditor
extends VBoxContainer

signal changed(message: String)

var _strip: Array = []
var _grid: GridContainer
var _add_grid: GridContainer
var _count: Label
var _stats: Label
var _status: Label

func _ready() -> void:
	add_theme_constant_override("separation", 12)
	_strip = BalanceData.get_data()["run"]["starting_ribbon"].duplicate()
	_build()
	refresh()

func _build() -> void:
	add_child(UITheme.label("СТАРТОВАЯ ЛЕНТА", 18, UITheme.GOLD))
	var hint := UITheme.label("Нажмите на символ в ленте, чтобы удалить одну копию. Справа добавляются новые символы. Все ячейки имеют равный шанс.", 13, UITheme.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(hint)
	var main := HBoxContainer.new()
	main.add_theme_constant_override("separation", 16)
	add_child(main)
	var left := UITheme.panel(main)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var left_content := VBoxContainer.new()
	left_content.add_theme_constant_override("separation", 10)
	left.add_child(left_content)
	_count = UITheme.label("", 18, UITheme.GOLD)
	left_content.add_child(_count)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	left_content.add_child(_grid)
	_stats = UITheme.label("", 13, UITheme.MUTED)
	_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left_content.add_child(_stats)
	var right := UITheme.panel(main)
	right.custom_minimum_size.x = 350
	var right_content := VBoxContainer.new()
	right_content.add_theme_constant_override("separation", 10)
	right.add_child(right_content)
	right_content.add_child(UITheme.label("ДОБАВИТЬ СИМВОЛ", 16, UITheme.GOLD))
	_add_grid = GridContainer.new()
	_add_grid.columns = 2
	_add_grid.add_theme_constant_override("h_separation", 7)
	_add_grid.add_theme_constant_override("v_separation", 7)
	right_content.add_child(_add_grid)
	_rebuild_add_buttons()
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	add_child(buttons)
	var reset := UITheme.button("ВЕРНУТЬ БАЗОВУЮ ЛЕНТУ", UITheme.BLUE)
	reset.pressed.connect(_reset)
	buttons.add_child(reset)
	var save := UITheme.button("СОХРАНИТЬ ЛЕНТУ", UITheme.GOLD)
	save.pressed.connect(_save)
	buttons.add_child(save)
	_status = UITheme.label("Изменения применяются к новому забегу", 13, UITheme.MUTED)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	buttons.add_child(_status)

func _rebuild_add_buttons() -> void:
	for child in _add_grid.get_children():
		_add_grid.remove_child(child)
		child.queue_free()
	for symbol_id in BalanceData.get_data()["symbols"]:
		var symbol := RibbonSymbol.new(str(symbol_id))
		var add := UITheme.button("+  %s  %s" % [symbol.short, symbol.display_name], symbol.color)
		add.custom_minimum_size = Vector2(150, 42)
		add.add_theme_font_size_override("font_size", 13)
		add.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add.pressed.connect(_add_symbol.bind(str(symbol_id)))
		_add_grid.add_child(add)

func reload() -> void:
	if _grid == null:
		return
	_strip = BalanceData.get_data()["run"]["starting_ribbon"].duplicate()
	_rebuild_add_buttons()
	refresh()

func refresh() -> void:
	if _grid == null:
		return
	var minimum := int(BalanceData.get_data()["run"]["min_ribbon_size"])
	var maximum := int(BalanceData.get_data()["run"]["max_ribbon_size"])
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	for index in range(_strip.size()):
		var symbol := RibbonSymbol.new(str(_strip[index]))
		var item := UITheme.button("%s  %s  ×" % [symbol.short, symbol.display_name], symbol.color)
		item.custom_minimum_size = Vector2(140, 46)
		item.add_theme_font_size_override("font_size", 13)
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.disabled = _strip.size() <= minimum
		item.pressed.connect(_remove_symbol.bind(index))
		_grid.add_child(item)
	_count.text = "ЛЕНТА  %d / %d  •  минимум %d" % [_strip.size(), maximum, minimum]
	for button in _add_grid.get_children():
		button.disabled = _strip.size() >= maximum
	var counts: Dictionary = {}
	for symbol_id in _strip:
		counts[symbol_id] = int(counts.get(symbol_id, 0)) + 1
	var parts: Array = []
	for symbol_id in counts:
		parts.append("%s %.0f%%" % [BalanceData.symbol_data(str(symbol_id))["name"], 100.0 * float(counts[symbol_id]) / maxi(1, _strip.size())])
	_stats.text = "Шанс в ячейке:  " + "  •  ".join(parts)

func _add_symbol(symbol_id: String) -> void:
	if _strip.size() >= int(BalanceData.get_data()["run"]["max_ribbon_size"]):
		return
	_strip.append(symbol_id)
	_apply("%s добавлен" % BalanceData.symbol_data(symbol_id)["name"])

func _remove_symbol(index: int) -> void:
	if _strip.size() <= int(BalanceData.get_data()["run"]["min_ribbon_size"]) or index < 0 or index >= _strip.size():
		return
	var symbol_id := str(_strip[index])
	_strip.remove_at(index)
	_apply("%s удалён" % BalanceData.symbol_data(symbol_id)["name"])

func _reset() -> void:
	_strip = BalanceData.get_data()["run"]["factory_starting_ribbon"].duplicate()
	_apply("Восстановлена базовая лента")

func _apply(message: String) -> void:
	BalanceData.write_value(["run", "starting_ribbon"], _strip.duplicate())
	_status.text = message + " — сохраните ленту"
	refresh()
	changed.emit(message)

func _save() -> void:
	BalanceData.write_value(["run", "starting_ribbon"], _strip.duplicate())
	if BalanceData.save_to_disk():
		_status.text = "Стартовая лента сохранена"
		changed.emit("Стартовая лента сохранена")
	else:
		_status.text = "Не удалось сохранить data/balance.json"

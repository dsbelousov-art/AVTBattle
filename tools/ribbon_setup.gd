extends Control

var _strip: Array = []
var _grid: GridContainer
var _add_grid: GridContainer
var _count: Label
var _stats: Label
var _status: Label
var _save_button: Button
var _play_button: Button
var balance_path: String = "res://data/balance.json"

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_strip = BalanceData.get_data()["run"]["starting_ribbon"].duplicate()
	_build()
	_refresh()

func _build() -> void:
	var background := ColorRect.new()
	background.color = UITheme.BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_bottom", 30)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 16)
	margin.add_child(page)
	var title := UITheme.label("НАСТРОЙКА СТАРТОВОЙ ЛЕНТЫ", 28, UITheme.GOLD)
	page.add_child(title)
	var subtitle := UITheme.label("Состав используется в новой игре. Нажмите на символ в ленте, чтобы удалить его. Размер — от 6 до 20.", 14, UITheme.MUTED)
	page.add_child(subtitle)
	var main := HBoxContainer.new()
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 18)
	page.add_child(main)
	var left := UITheme.panel(main)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var left_content := VBoxContainer.new()
	left_content.add_theme_constant_override("separation", 12)
	left.add_child(left_content)
	_count = UITheme.label("", 20, UITheme.GOLD)
	left_content.add_child(_count)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 9)
	_grid.add_theme_constant_override("v_separation", 9)
	left_content.add_child(_grid)
	_stats = UITheme.label("", 14, UITheme.MUTED)
	_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left_content.add_child(_stats)
	var right := UITheme.panel(main)
	right.custom_minimum_size.x = 390
	var right_content := VBoxContainer.new()
	right_content.add_theme_constant_override("separation", 12)
	right.add_child(right_content)
	right_content.add_child(UITheme.label("ДОБАВИТЬ СИМВОЛ", 18, UITheme.GOLD))
	_add_grid = GridContainer.new()
	_add_grid.columns = 2
	_add_grid.add_theme_constant_override("h_separation", 9)
	_add_grid.add_theme_constant_override("v_separation", 9)
	right_content.add_child(_add_grid)
	for symbol_id in BalanceData.get_data()["symbols"]:
		var symbol := RibbonSymbol.new(symbol_id)
		var add := UITheme.button("%s  %s" % [symbol.short, symbol.display_name], symbol.color)
		add.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add.pressed.connect(_add_symbol.bind(symbol_id))
		_add_grid.add_child(add)
	var symbols: Dictionary = BalanceData.get_data()["symbols"]
	var effects := UITheme.label("Доблесть: +%d%% урона до конца волны. Золото: +%d золота. Обе линии дают по наезднику." % [roundi(symbols.charge.amount * 100), roundi(symbols.gold.amount)], 13, UITheme.MUTED)
	effects.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right_content.add_child(effects)
	_status = UITheme.label("Изменения применятся к следующей новой игре.", 14, UITheme.MUTED)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_content.add_child(_status)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	page.add_child(buttons)
	var reset := UITheme.button("СБРОСИТЬ К БАЗОВОЙ ЛЕНТЕ", UITheme.BLUE)
	reset.custom_minimum_size.x = 300
	reset.pressed.connect(_reset)
	buttons.add_child(reset)
	UITheme.spacer(buttons)
	_save_button = UITheme.button("СОХРАНИТЬ", UITheme.GOLD)
	_save_button.custom_minimum_size.x = 220
	_save_button.pressed.connect(_save)
	buttons.add_child(_save_button)
	_play_button = UITheme.button("СОХРАНИТЬ И ИГРАТЬ", UITheme.GREEN)
	_play_button.custom_minimum_size.x = 260
	_play_button.pressed.connect(_save_and_play)
	buttons.add_child(_play_button)

func _refresh() -> void:
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	for index in range(_strip.size()):
		var symbol := RibbonSymbol.new(_strip[index])
		var item := UITheme.button("%s  %s  ×" % [symbol.short, symbol.display_name], symbol.color)
		item.custom_minimum_size = Vector2(160, 52)
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.disabled = _strip.size() <= 6
		item.pressed.connect(_remove_symbol.bind(index))
		_grid.add_child(item)
	_count.text = "ЛЕНТА  %d / 20" % _strip.size()
	for index in range(_add_grid.get_child_count()):
		_add_grid.get_child(index).disabled = _strip.size() >= 20
	var counts: Dictionary = {}
	for symbol_id in _strip:
		counts[symbol_id] = int(counts.get(symbol_id, 0)) + 1
	var parts: Array = []
	for symbol_id in counts:
		parts.append("%s %.0f%%" % [BalanceData.symbol_data(symbol_id)["name"], 100.0 * counts[symbol_id] / _strip.size()])
	_stats.text = "Шанс в ячейке:  " + "  •  ".join(parts)

func _add_symbol(symbol_id: String) -> void:
	if _strip.size() >= 20:
		return
	_strip.append(symbol_id)
	_status.text = "%s добавлен." % BalanceData.symbol_data(symbol_id)["name"]
	_refresh()

func _remove_symbol(index: int) -> void:
	if _strip.size() <= 6 or index < 0 or index >= _strip.size():
		return
	var removed: String = _strip[index]
	_strip.remove_at(index)
	_status.text = "%s удалён." % BalanceData.symbol_data(removed)["name"]
	_refresh()

func _reset() -> void:
	_strip = BalanceData.get_data()["run"]["factory_starting_ribbon"].duplicate()
	_status.text = "Восстановлена базовая лента. Сохраните изменения."
	_refresh()

func _write() -> bool:
	var data := BalanceData.get_data().duplicate(true)
	data["run"]["starting_ribbon"] = _strip.duplicate()
	var file := FileAccess.open(balance_path, FileAccess.WRITE)
	if file == null:
		_status.text = "Не удалось записать data/balance.json"
		_status.add_theme_color_override("font_color", UITheme.RED)
		return false
	file.store_string(JSON.stringify(data, "\t"))
	BalanceData.reload()
	_status.text = "Стартовая лента сохранена в data/balance.json"
	_status.add_theme_color_override("font_color", UITheme.GREEN)
	return true

func _save() -> void:
	_write()

func _save_and_play() -> void:
	if _write():
		GameState.start_new_run()

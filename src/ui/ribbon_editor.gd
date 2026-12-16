extends PanelContainer

signal symbol_selected(index: int)

var selected_index: int = -1
var _grid: GridContainer
var _stats: Label
var _count: Label

func _ready() -> void:
	add_theme_stylebox_override("panel", UITheme.style(UITheme.PANEL))
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	add_child(content)
	_count = UITheme.label("", 18, UITheme.GOLD)
	content.add_child(_count)
	var hint := UITheme.label("Выберите символ, чтобы удалить его. Все ячейки имеют равный шанс.", 13, UITheme.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(hint)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	content.add_child(_grid)
	_stats = UITheme.label("", 13, UITheme.MUTED)
	_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_stats)
	EventBus.ribbon_changed.connect(refresh)
	refresh()

func refresh() -> void:
	if _grid == null:
		return
	if selected_index >= RunState.ribbon.size():
		selected_index = -1
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	for index in range(RunState.ribbon.size()):
		var symbol := RibbonSymbol.new(RunState.ribbon[index])
		var item := UITheme.button("%s  %s" % [symbol.short, symbol.display_name], UITheme.GOLD if index == selected_index else symbol.color)
		item.custom_minimum_size = Vector2(125, 52)
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.pressed.connect(_select.bind(index))
		_grid.add_child(item)
	_count.text = "БОЕВАЯ ЛЕНТА   %d / %d" % [RunState.ribbon.size(), int(BalanceData.get_data()["run"]["max_ribbon_size"])]
	var counts: Dictionary = {}
	for symbol_id in RunState.ribbon:
		counts[symbol_id] = int(counts.get(symbol_id, 0)) + 1
	var parts: Array = []
	for symbol_id in counts:
		var symbol := RibbonSymbol.new(symbol_id)
		parts.append("%s %.0f%%" % [symbol.display_name, 100.0 * counts[symbol_id] / RunState.ribbon.size()])
	_stats.text = "Шанс в ячейке:  " + "  •  ".join(parts)

func _select(index: int) -> void:
	selected_index = index
	refresh()
	symbol_selected.emit(index)

extends Control

signal muster_finished

const IconScript := preload("res://src/ui/ui_icon.gd")

var _cells: Array = []
var _icons: Array = []
var _names: Array = []
var _grid: GridContainer
var _strip: Array = []
var _result: MusterResult
var _mustering: bool = false
var _elapsed: float = 0.0
var _frame: int = 0
var _frame_clock: float = 0.0
var _redraw_column: int = -1

func _ready() -> void:
	custom_minimum_size = Vector2(360, 324)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	_grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_grid)
	for index in range(9):
		var cell := PanelContainer.new()
		cell.custom_minimum_size = Vector2(108, 98)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_grid.add_child(cell)
		var content := VBoxContainer.new()
		content.alignment = BoxContainer.ALIGNMENT_CENTER
		content.add_theme_constant_override("separation", 0)
		cell.add_child(content)
		var icon_host := Control.new()
		icon_host.custom_minimum_size = Vector2(64, 58)
		icon_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
		icon_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(icon_host)
		var icon := IconScript.new()
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon_host.add_child(icon)
		var name_label := UITheme.label("", 12, UITheme.MUTED)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		content.add_child(name_label)
		UITheme.ornament(cell)
		_cells.append(cell)
		_icons.append(icon)
		_names.append(name_label)
	_strip = RunState.ribbon.duplicate()
	for index in range(9):
		_set_cell(index, _strip[index % _strip.size()])

func animate_muster(result: MusterResult, strip: Array) -> void:
	_result = result
	_strip = strip.duplicate()
	_redraw_column = -1
	_mustering = true
	_elapsed = 0.0
	_frame = 0
	_frame_clock = 0.0
	for cell in _cells:
		cell.add_theme_stylebox_override("panel", _cell_style(UITheme.INSET, UITheme.BORDER))

func animate_column(result: MusterResult, column: int, strip: Array) -> void:
	animate_muster(result, strip)
	_redraw_column = column

func _process(delta: float) -> void:
	if not _mustering:
		return
	_elapsed += delta
	_frame_clock += delta
	if _frame_clock >= 0.055:
		_frame_clock = 0.0
		_frame += 1
	var duration := float(BalanceData.get_data()["timing"]["muster_seconds"])
	var delay := float(BalanceData.get_data()["timing"]["muster_column_delay"])
	for index in range(9):
		if _redraw_column >= 0 and index % 3 != _redraw_column:
			continue
		var stop_time := duration if _redraw_column >= 0 else duration - float(2 - index % 3) * delay
		if _elapsed < stop_time:
			_set_cell(index, _strip[(_frame * 2 + index * 3 + _frame / 3) % _strip.size()])
		elif not _result.grid.is_empty():
			_set_cell(index, _result.grid[index])
	if _elapsed >= duration:
		_mustering = false
		for index in range(9):
			_set_cell(index, _result.grid[index])
		_highlight_wins()
		muster_finished.emit()

func _set_cell(index: int, symbol_id: String) -> void:
	var symbol := RibbonSymbol.new(symbol_id)
	_icons[index].kind = symbol.id if symbol.effect == "unit" else ("coin" if symbol.effect == "gold" else "charge")
	_icons[index].ink = _symbol_ink(symbol)
	_names[index].text = symbol.display_name
	_cells[index].add_theme_stylebox_override("panel", _cell_style(UITheme.INSET, symbol.color.darkened(0.35)))

func _symbol_ink(symbol: RibbonSymbol) -> Color:
	match symbol.id:
		"guardian": return UITheme.BLUE
		"archer", "gold": return UITheme.GOLD
		"healer": return UITheme.GREEN
		"lancer": return UITheme.TEXT
		"charge": return UITheme.BLUE
		_: return symbol.color.lightened(0.15)

func _cell_style(fill: Color, border: Color) -> StyleBoxFlat:
	var box := UITheme.style(fill, border)
	box.content_margin_left = 6
	box.content_margin_right = 6
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	return box

func _highlight_wins() -> void:
	var highlighted: Array = []
	for line in _result.winning_lines:
		for index in line["cells"]:
			if not highlighted.has(index):
				highlighted.append(index)
	for index in highlighted:
		_cells[index].add_theme_stylebox_override("panel", _cell_style(Color(UITheme.SELECTION, 0.16), UITheme.SELECTION))
		_names[index].add_theme_color_override("font_color", UITheme.GOLD)

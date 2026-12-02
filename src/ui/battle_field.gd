extends Control

const UnitViewScene := preload("res://scenes/components/unit_view.tscn")

var _views: Dictionary = {}
var _allies: Array = []
var _enemies: Array = []
var _message: Label
var _traces: Array = []
var _unit_scale: float = 1.0

func _ready() -> void:
	custom_minimum_size = Vector2(650, 340)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	clip_contents = true
	_message = UITheme.label("Сначала сделайте ставку", 18, UITheme.MUTED)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_message.position = Vector2(-240, -46)
	_message.size = Vector2(480, 30)
	add_child(_message)

func set_units(allies: Array, enemies: Array) -> void:
	_allies = allies
	_enemies = enemies
	for view in _views.values():
		view.queue_free()
	_views.clear()
	for unit in allies + enemies:
		var view := UnitViewScene.instantiate()
		add_child(view)
		view.setup(unit, _screen_position(unit.position))
		_views[unit.uid] = view
	_message.visible = false
	sync_units()

func sync_units() -> void:
	_update_unit_scale()
	for unit in _allies + _enemies:
		if not _views.has(unit.uid):
			var view := UnitViewScene.instantiate()
			add_child(view)
			view.setup(unit, _screen_position(unit.position))
			view.scale = Vector2.ONE * _unit_scale
			_views[unit.uid] = view
		var view: Node2D = _views[unit.uid]
		view.visible = unit.is_alive()
		view.target_position = _screen_position(unit.position)

func _update_unit_scale() -> void:
	var count: int = 0
	for unit in _allies + _enemies:
		if unit.is_alive():
			count += 1
	var battle: Dictionary = BalanceData.get_data()["battle"]
	var full_scale_count := int(battle["full_scale_unit_count"])
	_unit_scale = clampf(sqrt(float(full_scale_count) / float(count)), float(battle["min_unit_scale"]), 1.0) if count > full_scale_count else 1.0
	for view in _views.values():
		view.scale = Vector2.ONE * _unit_scale

func handle_event(event: Dictionary) -> void:
	if _views.has(event.get("target", 0)):
		_views[event["target"]].flash_hit()
	if _views.has(event.get("source", 0)) and event["kind"] in ["attack", "aoe", "summon"]:
		_views[event["source"]].flash_attack()
	if event["kind"] == "level_up" and _views.has(event.get("source", 0)):
		_views[event["source"]].flash_level()
	if event["kind"] == "attack" and _views.has(event.get("source", 0)) and _views.has(event.get("target", 0)):
		var source = _views[event["source"]]
		var target = _views[event["target"]]
		_traces.append({"from": source.position, "to": target.position, "time": 0.13, "color": source.unit.data.color})

func show_message(text: String, color: Color = UITheme.TEXT) -> void:
	_message.text = text
	_message.add_theme_color_override("font_color", color)
	_message.visible = true

func _process(delta: float) -> void:
	for index in range(_traces.size() - 1, -1, -1):
		_traces[index]["time"] -= delta
		if _traces[index]["time"] <= 0.0:
			_traces.remove_at(index)
	sync_units()
	queue_redraw()

func _screen_position(logical: Vector2) -> Vector2:
	var battle: Dictionary = BalanceData.get_data()["battle"]
	return Vector2(logical.x / float(battle["field_width"]) * size.x, logical.y / float(battle["field_height"]) * size.y)

func _draw() -> void:
	draw_style_box(UITheme.style(Color("#0e1827"), UITheme.BORDER), Rect2(Vector2.ZERO, size))
	for trace in _traces:
		draw_line(trace["from"], trace["to"], trace["color"], 2.0, true)
	for index in range(1, 6):
		var y := size.y * index / 6.0
		draw_line(Vector2(12, y), Vector2(size.x - 12, y), Color(1, 1, 1, 0.025), 1)
	draw_dashed_line(Vector2(size.x / 2, 18), Vector2(size.x / 2, size.y - 18), Color(0.95, 0.8, 0.38, 0.18), 1, 8)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(18, 27), "ВАША АРМИЯ", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UITheme.BLUE)
	draw_string(font, Vector2(size.x - 105, 27), "ВРАГИ", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UITheme.RED)

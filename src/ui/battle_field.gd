extends Control

signal spell_dropped(hand_index: int, logical_position: Vector2)

const UnitViewScene := preload("res://scenes/components/unit_view.tscn")
const ARROW_TEXTURE := preload("res://assets/tiny_rpg/arrow.png")

var _tooltip := Label.new()
var _views: Dictionary = {}
var _allies: Array = []
var _enemies: Array = []
var _traces: Array = []
var _rifts: Array = []
var _unit_scale: float = 1.0
var _field_scale: float = 1.0
var _battle: BattleSystem
var _spell_bursts: Array = []
var accept_spell_drops: bool = false

func _ready() -> void:
	custom_minimum_size = Vector2(650, 282)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	clip_contents = true
	_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip.z_index = 10
	_tooltip.add_theme_stylebox_override("normal", preload("strongholds/campaign.gd").border("slate", 12))
	_tooltip.add_theme_color_override("font_color", UITheme.TEXT)
	_tooltip.add_theme_font_size_override("font_size", 16)
	_tooltip.hide()
	add_child(_tooltip)

func set_battle(battle: BattleSystem) -> void:
	_battle = battle

func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return accept_spell_drops and data is Dictionary and data.get("type", "") == "spell"

func _drop_data(at_position: Vector2, data: Variant) -> void:
	if not _can_drop_data(at_position, data):
		return
	var battle: Dictionary = BalanceData.get_data()["battle"]
	var center := size * 0.5
	var raw := center + (at_position - center) * _field_scale
	var logical := Vector2(raw.x / maxf(1.0, size.x) * float(battle["field_width"]), raw.y / maxf(1.0, size.y) * float(battle["field_height"]))
	spell_dropped.emit(int(data["hand_index"]), logical)

func set_units(allies: Array, enemies: Array) -> void:
	_allies = allies
	_enemies = enemies
	_rifts.clear()
	for view in _views.values():
		view.queue_free()
	_views.clear()
	for unit in allies + enemies:
		var view := UnitViewScene.instantiate()
		add_child(view)
		view.setup(unit, _screen_position(unit.position))
		_views[unit.uid] = view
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
		if unit.is_alive():
			view.restore_alive()
		else:
			view.play_death()
		view.visible = view.should_be_visible()
		view.target_position = _screen_position(unit.position)

func _update_unit_scale() -> void:
	var count: int = 0
	for unit in _allies + _enemies:
		if unit.is_alive():
			count += 1
	var battle: Dictionary = BalanceData.get_data()["battle"]
	var full_scale_count := int(battle["full_scale_unit_count"])
	_unit_scale = clampf(sqrt(float(full_scale_count) / float(count)), float(battle["min_unit_scale"]), 1.0) if count > full_scale_count else 1.0
	_unit_scale *= clampf(size.y / 326.0,1.0,1.35)
	_field_scale = 1.0
	for view in _views.values():
		view.scale = Vector2.ONE * _unit_scale

func set_rifts(rifts: Array) -> void:
	_rifts = rifts.duplicate(true)

func handle_event(event: Dictionary) -> void:
	if event.get("kind", "") == "spell":
		_spell_bursts.append({"position": event.get("position", Vector2.ZERO), "radius": float(event.get("radius", 60.0)), "kind": event.get("spell_kind", ""), "time": 0.5})
	if _views.has(event.get("target", 0)):
		if event.get("kind", "") == "block":
			_views[event["target"]].flash_block()
		else:
			_views[event["target"]].flash_hit()
	if _views.has(event.get("source", 0)) and event["kind"] in ["attack", "aoe", "summon", "heal"]:
		_views[event["source"]].flash_attack(event["kind"])
	if event["kind"] == "level_up" and _views.has(event.get("source", 0)):
		_views[event["source"]].flash_level()
	if event["kind"] == "attack" and _views.has(event.get("source", 0)) and _views.has(event.get("target", 0)):
		var source = _views[event["source"]]
		var target = _views[event["target"]]
		var projectile: bool = source.unit.data.attack_range >= 100.0
		var duration: float = 0.28 if projectile else 0.13
		_traces.append({"from": source.position, "to": target.position, "time": duration, "duration": duration, "color": source.unit.data.color, "projectile": projectile})

func _process(delta: float) -> void:
	for index in range(_spell_bursts.size() - 1, -1, -1):
		_spell_bursts[index]["time"] = float(_spell_bursts[index]["time"]) - delta
		if float(_spell_bursts[index]["time"]) <= 0.0:
			_spell_bursts.remove_at(index)
	for index in range(_traces.size() - 1, -1, -1):
		_traces[index]["time"] -= delta
		if _traces[index]["time"] <= 0.0:
			_traces.remove_at(index)
	sync_units()
	_update_hover(get_local_mouse_position() if get_window().has_focus() else Vector2.INF)
	queue_redraw()

func _update_hover(point: Vector2) -> void:
	var nearest: Node2D
	if Rect2(Vector2.ZERO, size).has_point(point) and not get_viewport().gui_is_dragging():
		var best := INF
		for view in _views.values():
			if not view.visible or not view.unit.is_alive():
				continue
			var offset: Vector2 = (point - view.position) / view.scale
			if absf(offset.x) > 25 or offset.y < -36 or offset.y > 30:
				continue
			if offset.length_squared() < best:
				best = offset.length_squared()
				nearest = view
	if nearest == null:
		_tooltip.hide()
		return
	var details: String = nearest.hover_text()
	if _tooltip.text != details:
		_tooltip.text = details
		_tooltip.reset_size()
	var pos := point + Vector2(18, 14)
	if pos.x + _tooltip.size.x > size.x:
		pos.x = point.x - _tooltip.size.x - 18
	_tooltip.position = pos.clamp(Vector2.ZERO, size - _tooltip.size).floor()
	_tooltip.show()

func _screen_position(logical: Vector2) -> Vector2:
	var battle: Dictionary = BalanceData.get_data()["battle"]
	var raw := Vector2(logical.x / float(battle["field_width"]) * size.x, logical.y / float(battle["field_height"]) * size.y)
	var center := size * 0.5
	return center + (raw - center) / _field_scale

func _draw_spell_zone(zone: Dictionary) -> void:
	var kind := str(zone.get("kind", zone.get("effect", "")))
	var color := _spell_color(kind)
	var center := _screen_position(zone.get("position", Vector2.ZERO))
	var battle: Dictionary = BalanceData.get_data()["battle"]
	if kind in ["wall", "fire_wall"] and zone.has("width") and zone.has("height"):
		var logical_size := Vector2(float(zone["width"]), float(zone["height"]))
		var screen_size := Vector2(logical_size.x / float(battle["field_width"]) * size.x, logical_size.y / float(battle["field_height"]) * size.y) / _field_scale
		var rect := Rect2(center - screen_size * 0.5, screen_size)
		draw_rect(rect, Color(color, 0.28))
		draw_rect(rect, color, false, 2.0)
		if kind == "wall":
			for y in range(int(rect.position.y) + 8, int(rect.end.y), 14):
				draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y - 8), Color(color, 0.65), 2.0)
	else:
		var radius := float(zone.get("radius", 60.0)) / float(battle["field_width"]) * size.x / _field_scale
		draw_circle(center, radius, Color(color, 0.14))
		draw_arc(center, radius, 0.0, TAU, 64, color, 2.0, true)
		if kind == "meteor":
			draw_arc(center, radius * 0.55, 0.0, TAU, 40, Color(color, 0.7), 2.0, true)

func _spell_color(kind: String) -> Color:
	match kind:
		"heal_area", "revive": return UITheme.GREEN
		"poison": return Color("#80ed99")
		"wall": return Color("#a0a7b4")
		"dome", "ice": return UITheme.BLUE
		"gravity": return Color("#c793ff")
		"lightning": return UITheme.GOLD
		_: return UITheme.RED

func _draw() -> void:
	draw_texture_rect(preload("res://assets/strongholds/soil.png"),Rect2(Vector2.ZERO,size),true)
	for rift in _rifts:
		var center := _screen_position(rift["position"])
		var radius := float(rift["radius"]) * size.x / float(BalanceData.get_data()["battle"]["field_width"]) / _field_scale
		draw_circle(center, radius, Color(0.45, 0.25, 0.75, 0.12))
		draw_arc(center, radius, 0.0, TAU, 40, Color(0.75, 0.45, 1.0, 0.65), 2.0, true)
	for trace in _traces:
		if trace.get("projectile", false):
			var progress: float = 1.0 - float(trace["time"]) / float(trace["duration"])
			var arrow_position: Vector2 = trace["from"].lerp(trace["to"], progress)
			var arrow_angle: float = (trace["to"] - trace["from"]).angle() + PI
			draw_set_transform(arrow_position, arrow_angle, Vector2.ONE)
			draw_texture_rect(ARROW_TEXTURE, Rect2(-50, -50, 100, 100), false)
			draw_set_transform(Vector2.ZERO)
		else:
			draw_line(trace["from"], trace["to"], trace["color"], 2.0, true)
	for index in range(1, 6):
		var y := size.y * index / 6.0
		draw_line(Vector2(12, y), Vector2(size.x - 12, y), Color(1, 1, 1, 0.025), 1)
	draw_dashed_line(Vector2(size.x / 2, 18), Vector2(size.x / 2, size.y - 18), Color(0.95, 0.8, 0.38, 0.18), 1, 8)
	if _battle != null:
		for zone in _battle.get_spell_visuals():
			_draw_spell_zone(zone)
	for burst in _spell_bursts:
		_draw_spell_zone({"kind": burst["kind"], "position": burst["position"], "radius": float(burst["radius"]) * (1.0 + (0.5 - float(burst["time"])) * 0.4)})

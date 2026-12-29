extends Control

signal spell_dropped(hand_index: int, logical_position: Vector2)

# Only units without a finished HD profile need the temporary stand-in.
const BATTLE_SKIN_OVERRIDE := "dawn_berserker"
const UnitViewScene := preload("res://scenes/components/unit_view.tscn")
const ARROW_TEXTURE := preload("res://assets/tiny_rpg/arrow.png")
const DAWN_ARROW := preload("res://assets/tiny_rpg/dawn_archer/arrow.png")
var battle_time_scale := 1.0:
	set(value):
		battle_time_scale = value
		for view in _views.values():
			view.battle_time_scale = value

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

func _battle_skin(unit: UnitInstance) -> String:
	if UnitAnimation.profile_for(unit) in UnitAnimation.HD_SHEETS:
		return ""
	return BATTLE_SKIN_OVERRIDE

func set_units(allies: Array, enemies: Array) -> void:
	_allies = allies
	_enemies = enemies
	_rifts.clear()
	_traces.clear()
	for view in _views.values():
		view.queue_free()
	_views.clear()
	for unit in allies + enemies:
		var view := UnitViewScene.instantiate()
		add_child(view)
		view.setup(unit, _screen_position(unit.position), _battle_skin(unit))
		view.battle_time_scale = battle_time_scale
		_views[unit.uid] = view
	sync_units()

func sync_units() -> void:
	_update_unit_scale()
	for unit in _allies + _enemies:
		if not _views.has(unit.uid):
			var view := UnitViewScene.instantiate()
			add_child(view)
			view.setup(unit, _screen_position(unit.position), _battle_skin(unit))
			view.battle_time_scale = battle_time_scale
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
	var shooter = _views.get(event.get("source", 0))
	var sun_shot: bool = event["kind"] == "attack" and shooter != null and shooter._profile == "dawn_priest_light"
	var bow_shot: bool = event["kind"] == "attack" and shooter != null and shooter.is_bow_archer() and shooter.unit.data.attack_range >= 100.0
	if event.get("kind", "") == "spell":
		_spell_bursts.append({"position": event.get("position", Vector2.ZERO), "radius": float(event.get("radius", 60.0)), "kind": event.get("spell_kind", ""), "time": 0.5})
	if event["kind"] in ["heal", "echo"]:
		for uid in event.get("heal_targets", [event.get("target", 0)]):
			if _views.has(uid):
				_views[uid].flash_heal()
	elif _views.has(event.get("target", 0)):
		if event.get("kind", "") == "block":
			_views[event["target"]].flash_block()
		elif not bow_shot and not sun_shot:
			_views[event["target"]].flash_hit()
	if _views.has(event.get("source", 0)) and event["kind"] in ["attack", "aoe", "summon", "heal", "enrage"]:
		_views[event["source"]].flash_attack(event["kind"])
	if event["kind"] == "level_up" and _views.has(event.get("source", 0)):
		_views[event["source"]].flash_level()
	if event["kind"] == "attack" and shooter != null and _views.has(event.get("target", 0)):
		var source = _views[event["source"]]
		var target = _views[event["target"]]
		var projectile: bool = source.unit.data.attack_range >= 100.0
		var duration: float = 0.28 if projectile else 0.13
		if sun_shot:
			# Staff sun relative to the foot pivot at release, in atlas pixels.
			var sun := Vector2(-164 if source._left else 164, -499)
			var origin: Vector2 = source.transform * (source._sprite.position + sun * source._sprite_scale)
			_traces.append({"from":origin, "to":target.position, "time":duration, "duration":duration,
				"projectile":true, "light":true, "impact_uid":event.target, "just_released":true})
			return
		if source._profile in ["chaos_shaman", "chaos_fire", "chaos_ice"]:
			var tint := Color("87ac83")
			if source._profile == "chaos_fire":
				tint = Color("ff7429")
			elif source._profile == "chaos_ice":
				tint = Color("66ceff")
			var orb := Vector2(-218 if source._left else 218, -520)
			var origin: Vector2 = source.transform * (source._sprite.position + orb * source._sprite_scale)
			_traces.append({"from": origin, "to": target.position, "time": duration, "duration": duration,
				"projectile": true, "magic": tint, "just_released": true})
			return
		if bow_shot:
			var shot: Dictionary = source.aim_shot(target.position)
			if shot.contact:
				target.flash_hit()
				return
			duration = minf(duration, shot.from.distance_to(shot.to) / 750.0)
			shot.merge({"time": duration, "duration": duration, "projectile": true,
				"impact_uid": event["target"], "just_released": true})
			_traces.append(shot)
			return
		_traces.append({"from": source.position, "to": target.position, "time": duration, "duration": duration, "color": source.unit.data.color, "projectile": projectile})

func _process(delta: float) -> void:
	for index in range(_spell_bursts.size() - 1, -1, -1):
		_spell_bursts[index]["time"] = float(_spell_bursts[index]["time"]) - delta
		if float(_spell_bursts[index]["time"]) <= 0.0:
			_spell_bursts.remove_at(index)
	for index in range(_traces.size() - 1, -1, -1):
		var trace: Dictionary = _traces[index]
		if trace.get("light", false) and _views.has(trace.impact_uid):
			trace.to = _views[trace.impact_uid].position
		if trace.erase("just_released"):
			continue
		trace["time"] -= delta * (battle_time_scale if trace.has("arrow_scale") or trace.has("magic") or trace.get("light", false) else 1.0)
		if trace["time"] <= 0.0:
			if trace.has("impact_uid") and _views.has(trace["impact_uid"]):
				_views[trace["impact_uid"]].flash_hit()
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

func _fissure_point(point: Vector2) -> Vector2:
	# Fix the fracture to the ground so adjacent segments always meet.
	var noise := sin(point.x * 0.13 + point.y * 0.33) + 0.64 * cos(point.x * 0.53 - point.y * 0.23)
	return _screen_position(point) + Vector2(2 * sin(point.y * 0.4), 29 + 2.4 * noise) * _unit_scale

func _draw_fire() -> void:
	var spans := []
	var last := Vector2.INF
	for segment in _battle.fire_trail:
		var a := _fissure_point(segment.start)
		var b := _fissure_point(segment.end)
		var fade := smoothstep(0.0, 0.65, segment.life)
		var thickness := 0.73 + 0.21 * sin(segment.start.x * 0.24 + segment.start.y) + 0.16 * sin(segment.start.x * 0.67 + segment.start.y * 0.42)
		spans.append([a, b, fade, thickness])
		if last.distance_to(a) > 12 * _unit_scale:
			last = a
			var side := 1.0 if sin(a.x + a.y) > 0 else -1.0
			var fork := (b-a).normalized().rotated(side * 1.15) * _unit_scale
			var knee := a + fork * (9 + 3 * sin(a.x))
			var tip := knee + fork.rotated(-side * 0.88) * (8 + 4 * sin(a.y))
			var edge := fork.orthogonal()
			draw_colored_polygon(PackedVector2Array([a-edge*6, knee, a+edge*6]), Color("341319", fade))
			draw_polyline(PackedVector2Array([a,knee,tip]),Color("25101a",fade),4*_unit_scale)
			draw_line(a,knee,Color("f04a10",fade),2*_unit_scale)
			draw_line(knee,tip,Color("cd3d10",fade),_unit_scale)
	# Paint the entire crust before the molten seam, including at bends.
	for layer in [[21.0,"ff4b08",0.13],[14.0,"210e18",1.0],[10.0,"872017",1.0],[7.0,"f6550a",1.0],[3.0,"ffcc42",1.0]]:
		for span in spans:
			var width: float = layer[0] * _unit_scale * (0.65 + 0.35 * span[2]) * span[3]
			var tint := Color(layer[1], layer[2] * span[2])
			draw_line(span[0], span[1], tint, width)
			draw_circle(span[0], width * 0.5, tint)
			draw_circle(span[1], width * 0.5, tint)
	last = Vector2.INF
	for span in spans:
		var p: Vector2 = span[0]
		if last.distance_to(p) < 11 * _unit_scale:
			continue
		last = p
		var t := fposmod(_battle.elapsed * 1.7 + p.x * 0.37 + p.y * 0.71, 1.0)
		var spark := p + Vector2(sin(6*t)*3, -19*t) * _unit_scale
		draw_rect(Rect2(spark, Vector2(2, 3)*_unit_scale), Color("ffac2d", (1.0-t)*span[2]))

func _draw() -> void:
	if _battle != null and not _battle.fire_trail.is_empty():
		_draw_fire()
	for rift in _rifts:
		var center := _screen_position(rift["position"])
		var radius := float(rift["radius"]) * size.x / float(BalanceData.get_data()["battle"]["field_width"]) / _field_scale
		draw_circle(center, radius, Color(0.45, 0.25, 0.75, 0.12))
		draw_arc(center, radius, 0.0, TAU, 40, Color(0.75, 0.45, 1.0, 0.65), 2.0, true)
	for trace in _traces:
		if trace.get("projectile", false):
			var progress: float = 1.0 - float(trace["time"]) / float(trace["duration"])
			var arrow_position: Vector2 = trace["from"].lerp(trace["to"], progress)
			if trace.has("magic"):
				var tint: Color = trace.magic
				draw_circle(arrow_position, 10.0, Color(tint, 0.26))
				draw_circle(arrow_position, 5.0, tint)
				draw_circle(arrow_position, 2.5, Color.WHITE)
				continue
			if trace.get("light", false):
				draw_circle(arrow_position, 10.0, Color(1.0, 0.8, 0.25, 0.35))
				for ray in 8:
					var direction := Vector2.RIGHT.rotated(ray * TAU / 8 + progress)
					draw_line(arrow_position + direction * 4, arrow_position + direction * 7, Color.GOLD, 1.4)
				draw_circle(arrow_position, 4, Color.GOLD)
				draw_circle(arrow_position, 2.5, Color.WHITE)
				continue
			var arrow_angle: float = (trace["to"] - trace["from"]).angle() + PI
			if trace.has("arrow_scale"):
				draw_set_transform(arrow_position, arrow_angle, Vector2.ONE * float(trace["arrow_scale"]))
				draw_texture(DAWN_ARROW, Vector2(-3, -26))
			else:
				draw_set_transform(arrow_position, arrow_angle, Vector2.ONE)
				draw_texture_rect(ARROW_TEXTURE, Rect2(-50, -50, 100, 100), false)
			draw_set_transform(Vector2.ZERO)
		else:
			draw_line(trace["from"], trace["to"], trace["color"], 2.0, true)
	if _battle != null:
		for zone in _battle.get_spell_visuals():
			_draw_spell_zone(zone)
	for burst in _spell_bursts:
		_draw_spell_zone({"kind": burst["kind"], "position": burst["position"], "radius": float(burst["radius"]) * (1.0 + (0.5 - float(burst["time"])) * 0.4)})

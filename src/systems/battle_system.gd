class_name BattleSystem
extends RefCounted

var allies: Array = []
var enemies: Array = []
var units: Array = []
var elapsed: float = 0.0
var finished: bool = false
var victory: bool = false
var reason: String = ""
var damage_bonus: float = 0.0
var record_events: bool = true
var _pending_events: Array = []
var _full_log: Array = []
var _defeated: Array = []

func setup(spawned_allies: Array, spawned_enemies: Array, ally_damage_bonus: float = 0.0) -> void:
	allies = spawned_allies
	enemies = spawned_enemies
	units = allies + enemies
	damage_bonus = ally_damage_bonus
	elapsed = 0.0
	finished = false
	victory = false
	reason = ""
	_pending_events.clear()
	_full_log.clear()
	_defeated.clear()
	_log("start", "Бой: %d союзников против %d врагов" % [allies.size(), enemies.size()])
	_check_end()

func simulate(spawned_allies: Array, spawned_enemies: Array, ally_damage_bonus: float = 0.0) -> BattleResult:
	setup(spawned_allies, spawned_enemies, ally_damage_bonus)
	var tick := float(BalanceData.get_data()["battle"]["tick_seconds"])
	while not finished:
		step(tick)
	return get_result()

func step(delta: float) -> void:
	if finished:
		return
	elapsed += delta
	for unit in units:
		if unit.is_alive():
			unit.cooldown = maxf(0.0, unit.cooldown - delta)
			unit.special_cooldown = maxf(0.0, unit.special_cooldown - delta)
	for unit in units.duplicate():
		if unit.is_alive():
			_process_special(unit)
	for unit in units.duplicate():
		if not unit.is_alive():
			continue
		var targets := _alive(enemies if unit.side == "ally" else allies)
		if targets.is_empty():
			continue
		var target := _select_target(unit, targets)
		if target == null:
			continue
		unit.face_point(target.position)
		if _try_heal(unit):
			continue
		_hold_backline(unit)
		var distance: float = unit.position.distance_to(target.position)
		if distance <= unit.data.attack_range:
			_try_attack(unit, target)
		else:
			var travel: float = minf(distance - unit.data.attack_range, unit.data.speed * delta)
			unit.position += unit.position.direction_to(target.position) * travel
	_separate_units()
	for ally in _alive(allies):
		_hold_backline(ally)
	_check_end()
	if not finished and elapsed >= float(BalanceData.get_data()["battle"]["max_seconds"]):
		finished = true
		victory = false
		reason = "Время вышло: враги удержали поле"
		_log("timeout", reason)

func drain_events() -> Array:
	var result := _pending_events.duplicate()
	_pending_events.clear()
	return result

func get_result() -> BattleResult:
	var result := BattleResult.new()
	result.victory = victory
	result.duration = elapsed
	result.log = _full_log.duplicate()
	result.surviving_allies = _alive(allies).size()
	result.remaining_enemies = _alive(enemies).size()
	result.reason = reason
	return result

func _process_special(unit: UnitInstance) -> void:
	if unit.side != "enemy":
		return
	if unit.data.raw.has("enrage_threshold") and not unit.enraged and unit.health_ratio() < float(unit.data.raw["enrage_threshold"]):
		unit.enraged = true
		_log("enrage", "%s в ярости: скорость атаки ×%.1f" % [unit.data.display_name, float(unit.data.raw.get("enrage_attack_speed", 1.0))], unit.uid)
	if unit.special_cooldown > 0.0:
		return
	if unit.data.raw.has("aoe_interval"):
		var targets := _alive(allies)
		var hit: int = 0
		for ally in targets:
			if unit.position.distance_to(ally.position) <= float(unit.data.raw["aoe_radius"]):
				_apply_damage(ally, float(unit.data.raw["aoe_damage"]), unit.uid)
				hit += 1
		unit.special_cooldown = float(unit.data.raw["aoe_interval"])
		_log("aoe", "%s: удар по области, целей — %d" % [unit.data.display_name, hit], unit.uid)
	elif unit.data.raw.has("summon_interval"):
		var count := int(unit.data.raw["summon_count"])
		for index in range(count):
			var summoned := UnitInstance.new(UnitData.new(unit.data.raw["summon_unit"], "enemy"), unit.position + Vector2(45 + index * 25, -35 + index * 70))
			if unit.level > 1:
				summoned.set_progress(unit.level, 0.0, summoned.data.max_hp)
				summoned.hp = summoned.data.max_hp
			enemies.append(summoned)
			units.append(summoned)
		unit.special_cooldown = float(unit.data.raw["summon_interval"])
		_log("summon", "%s: призвано врагов — %d" % [unit.data.display_name, count], unit.uid)

func _try_heal(unit: UnitInstance) -> bool:
	if unit.side != "ally" or not unit.data.raw.has("heal_per_second") or unit.cooldown > 0.0:
		return false
	var target: UnitInstance = null
	var lowest_ratio: float = 1.0
	for ally in _alive(allies):
		if ally.health_ratio() < lowest_ratio:
			lowest_ratio = ally.health_ratio()
			target = ally
	if target == null:
		return false
	var amount := float(unit.data.raw["heal_per_second"])
	target.hp = minf(target.data.max_hp, target.hp + amount)
	unit.cooldown = 1.0 / unit.data.attacks_per_second
	unit.face_point(target.position)
	_log("heal", "Знахарь лечит: +%d HP" % int(amount), unit.uid, target.uid)
	return true

func _try_attack(unit: UnitInstance, target: UnitInstance) -> void:
	if unit.cooldown > 0.0:
		return
	var speed_multiplier := float(unit.data.raw.get("enrage_attack_speed", 1.0)) if unit.enraged else 1.0
	unit.cooldown = 1.0 / (unit.data.attacks_per_second * speed_multiplier)
	var amount := unit.data.damage * (1.0 + damage_bonus if unit.side == "ally" else 1.0)
	_apply_damage(target, amount, unit.uid)
	_log("attack", "%s наносит %.1f урона" % [unit.data.display_name, amount * (1.0 - float(target.data.raw.get("armor", 0.0)))], unit.uid, target.uid)

func _apply_damage(target: UnitInstance, amount: float, source_uid: int = 0) -> void:
	if not target.is_alive():
		return
	var reduced := amount * (1.0 - float(target.data.raw.get("armor", 0.0)))
	target.hp = maxf(0.0, target.hp - reduced)
	if not target.is_alive() and not _defeated.has(target.uid):
		_defeated.append(target.uid)
		_log("death", "%s погиб" % target.data.display_name, source_uid, target.uid)
		if target.side == "enemy":
			_grant_experience(float(target.data.raw.get("xp_reward", 0.0)))

func _grant_experience(amount: float) -> void:
	for ally in _alive(allies):
		var levels: int = ally.gain_experience(amount)
		if levels > 0:
			_log("level_up", "%s: уровень %d — характеристики выросли, HP восстановлено" % [ally.data.display_name, ally.level], ally.uid)

func _hold_backline(unit: UnitInstance) -> void:
	if unit.side != "ally" or unit.data.id != "archer":
		return
	var frontline: UnitInstance = null
	for candidate in _alive(allies):
		if candidate.data.id == "guardian" and (frontline == null or candidate.position.x > frontline.position.x):
			frontline = candidate
	if frontline == null:
		return
	var desired_x := frontline.position.x - float(BalanceData.get_data()["battle"]["archer_backline_distance"])
	unit.position.x = minf(unit.position.x, desired_x)

func _select_target(unit: UnitInstance, targets: Array) -> UnitInstance:
	if unit.data.raw.get("target", "") == "farthest_non_tank":
		var non_tanks := targets.filter(func(candidate: UnitInstance) -> bool: return candidate.data.id != "guardian")
		if not non_tanks.is_empty():
			targets = non_tanks
		var farthest: UnitInstance = targets[0]
		for candidate in targets:
			if unit.position.distance_squared_to(candidate.position) > unit.position.distance_squared_to(farthest.position):
				farthest = candidate
		return farthest
	var nearest: UnitInstance = targets[0]
	for candidate in targets:
		if unit.position.distance_squared_to(candidate.position) < unit.position.distance_squared_to(nearest.position):
			nearest = candidate
	return nearest

func _separate_units() -> void:
	var battle: Dictionary = BalanceData.get_data()["battle"]
	var cell_size := float(battle["boss_collision_radius"]) * 2.0
	for iteration in range(3):
		var active := _alive(units)
		var buckets: Dictionary = {}
		for unit in active:
			var cell := Vector2i(floori(unit.position.x / cell_size), floori(unit.position.y / cell_size))
			if not buckets.has(cell):
				buckets[cell] = []
			buckets[cell].append(unit)
		for first in active:
			var cell := Vector2i(floori(first.position.x / cell_size), floori(first.position.y / cell_size))
			for x_offset in range(-1, 2):
				for y_offset in range(-1, 2):
					var neighbor := cell + Vector2i(x_offset, y_offset)
					if not buckets.has(neighbor):
						continue
					for second in buckets[neighbor]:
						if first.uid < second.uid:
							_separate_pair(first, second)
		for unit in active:
			var radius := _collision_radius(unit)
			unit.position.x = clampf(unit.position.x, radius, float(battle["field_width"]) - radius)
			unit.position.y = clampf(unit.position.y, radius + 16.0, float(battle["field_height"]) - radius - 30.0)

func _separate_pair(first: UnitInstance, second: UnitInstance) -> void:
	var offset := second.position - first.position
	var distance := offset.length()
	var minimum := _collision_radius(first) + _collision_radius(second)
	if distance >= minimum:
		return
	var direction := offset / distance if distance > 0.001 else Vector2.from_angle(float((first.uid * 3 + second.uid * 5) % 8) * PI / 4.0)
	var correction := direction * (minimum - distance) * 0.5
	first.position -= correction
	second.position += correction

func _collision_radius(unit: UnitInstance) -> float:
	var battle: Dictionary = BalanceData.get_data()["battle"]
	return float(battle["boss_collision_radius"] if unit.data.is_boss else battle["collision_radius"])

func _alive(source: Array) -> Array:
	return source.filter(func(unit: UnitInstance) -> bool: return unit.is_alive())

func _check_end() -> void:
	if _alive(enemies).is_empty():
		finished = true
		victory = true
		reason = "Все враги повержены"
		_log("victory", reason)
	elif _alive(allies).is_empty():
		finished = true
		victory = false
		reason = "Армия уничтожена, спинов не осталось"
		_log("defeat", reason)

func _log(kind: String, text: String, source_uid: int = 0, target_uid: int = 0) -> void:
	if not record_events:
		return
	var event := {"kind": kind, "text": text, "time": elapsed, "source": source_uid, "target": target_uid}
	_pending_events.append(event)
	_full_log.append(event)

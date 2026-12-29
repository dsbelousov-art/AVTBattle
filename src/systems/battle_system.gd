class_name BattleSystem
extends RefCounted

var allies: Array = []
var enemies: Array = []
var units: Array = []
const TRAIL_LIFE := 3.0
const TRAIL_RADIUS := 16.0
const TRAIL_DPS := 8.0
var fire_trail: Array = []
var rifts: Array = []
var elapsed: float = 0.0
var finished: bool = false
var victory: bool = false
var reason: String = ""
var damage_bonus: float = 0.0
var enemy_power: float = 1.0
var record_events: bool = true
var _pending_events: Array = []
var _full_log: Array = []
var _defeated: Array = []
var _spell_modifiers: Dictionary = {}
var _zones: Array = []
var _delayed_spells: Array = []
var _polymorphs: Array = []
var _rage_remaining: float = 0.0
var _rage_data: Dictionary = {}

func setup(spawned_allies: Array, spawned_enemies: Array, ally_damage_bonus: float = 0.0, summoned_enemy_power: float = 1.0) -> void:
	allies = spawned_allies
	enemies = spawned_enemies
	units = allies + enemies
	rifts.clear()
	fire_trail.clear()
	damage_bonus = ally_damage_bonus
	enemy_power = summoned_enemy_power
	elapsed = 0.0
	finished = false
	victory = false
	reason = ""
	_pending_events.clear()
	_full_log.clear()
	_defeated.clear()
	_spell_modifiers = {"experience": 1.0, "healing": 1.0, "armor": 0.0, "attack_speed": 1.0, "crit_chance": 0.0, "crit_multiplier": 1.75}
	_zones.clear()
	_delayed_spells.clear()
	_polymorphs.clear()
	_rage_remaining = 0.0
	_rage_data.clear()
	for unit in allies:
		unit.special_cooldowns.clear()
		unit.shield_hp = 0.0
		unit.last_stand_used = false
		unit.revive_used = false
		unit.revive_remaining = 0.0
		unit.link_partner_uid = 0
		unit.link_remaining = 0.0
	_log("start", "Бой: %d союзников против %d врагов" % [allies.size(), enemies.size()])
	_apply_bastions()
	_apply_bulwarks()
	_check_end()

func apply_passive(data: Dictionary) -> void:
	match str(data.get("effect", "")):
		"experience", "healing", "attack_speed":
			var key := str(data["effect"])
			_spell_modifiers[key] = float(_spell_modifiers[key]) * float(data["multiplier"])
		"armor":
			_spell_modifiers["armor"] = minf(0.5, float(_spell_modifiers["armor"]) + float(data["amount"]))
		"critical":
			_spell_modifiers["crit_chance"] = minf(0.75, float(_spell_modifiers["crit_chance"]) + float(data["chance"]))
			_spell_modifiers["crit_multiplier"] = maxf(float(_spell_modifiers["crit_multiplier"]), float(data["multiplier"]))
		"loot":
			var bonuses: Dictionary = Services.run_state().battle_loot_bonuses
			bonuses["quantity"] = float(bonuses.get("quantity", 0.0)) + float(data["quantity"])
	_log("passive", "Пассивная карта: %s" % data["name"])

func cast_spell(data: Dictionary, target: Vector2) -> Dictionary:
	if finished:
		return {"success": false, "message": "Бой уже завершён"}
	var effect := str(data.get("effect", ""))
	var battle: Dictionary = BalanceData.get_data()["battle"]
	target.x = clampf(target.x, 0.0, float(battle["field_width"]))
	target.y = clampf(target.y, 0.0, float(battle["field_height"]))
	var count := 0
	match effect:
		"summon":
			var unit_ids: Array = []
			var available: Array = BalanceData.get_data()["allies"].keys().filter(func(unit_id: String) -> bool: return bool(BalanceData.ally_data(unit_id).get("summonable", true)))
			for index in range(int(data["count"])):
				unit_ids.append(Services.rng().pick(available))
			var summoned := SummonSystem.new().create_allies(unit_ids, allies)
			allies.append_array(summoned)
			units.append_array(summoned)
			count = summoned.size()
		"summon_unit":
			var unit_ids: Array = []
			for index in range(int(data["count"])):
				unit_ids.append(str(data["unit_id"]))
			var summoned := SummonSystem.new().create_allies(unit_ids, allies)
			allies.append_array(summoned)
			units.append_array(summoned)
			count = summoned.size()
		"lightning":
			for strike in range(int(data["strikes"])):
				var candidates := _alive(units)
				if candidates.is_empty():
					break
				var victim: UnitInstance = Services.rng().pick(candidates)
				_apply_damage(victim, float(data["damage"]))
				_spell_log("lightning", "Молния поражает %s" % victim.data.display_name, victim.position, 24.0)
				count += 1
		"rage":
			_rage_remaining = maxf(_rage_remaining, float(data["duration"]))
			_rage_data = data.duplicate(true)
		"revive":
			var candidates: Array = allies.filter(func(unit: UnitInstance) -> bool: return unit.can_revive())
			if candidates.is_empty():
				return {"success": false, "message": "Нет павших союзников — карта сохранена"}
			for index in range(mini(int(data["count"]), candidates.size())):
				var pick_index: int = Services.rng().index(candidates.size())
				var unit: UnitInstance = candidates[pick_index]
				candidates.remove_at(pick_index)
				_restore_fallen(unit, float(data["health"]))
				_spell_log(effect, "%s: %s возвращается в бой (%d HP)" % [data["name"], unit.data.display_name, ceili(unit.hp)], unit.position, 38.0)
			_check_end()
			return {"success": true, "message": "%s применена" % data["name"]}
		"polymorph":
			var candidates := _alive(enemies)
			for index in range(mini(int(data["count"]), candidates.size())):
				var pick_index: int = Services.rng().index(candidates.size())
				var unit: UnitInstance = candidates[pick_index]
				candidates.remove_at(pick_index)
				var ratio := unit.health_ratio()
				_polymorphs.append({"unit": unit, "remaining": float(data["duration"]), "original": unit.data})
				if unit.data.is_boss:
					unit.data = _weakened_boss_data(unit.data, float(data.get("boss_stat_multiplier", 0.7)))
				else:
					unit.data = UnitData.new("swarmer", "enemy")
					unit.stun_remaining = 0.0
				unit.hp = maxf(1.0, unit.data.max_hp * ratio)
				count += 1
		"freeze_all":
			for enemy in _alive(enemies):
				enemy.stun_remaining = maxf(enemy.stun_remaining, float(data["duration"]))
				count += 1
		"shuffle":
			for enemy in _alive(enemies):
				enemy.position = Vector2(float(battle["field_width"]) * (0.58 + Services.rng().randf() * 0.34), 35.0 + Services.rng().randf() * (float(battle["field_height"]) - 85.0))
				enemy.stun_remaining = maxf(enemy.stun_remaining, float(data["stun"]))
				enemy.cooldown = maxf(enemy.cooldown, float(data["stun"]))
				count += 1
		"burst":
			count = _area_damage(target, float(data["radius"]), float(data["damage"]))
		"heal_area":
			for unit in _alive(units):
				if unit.position.distance_to(target) <= float(data["radius"]):
					unit.hp = minf(unit.data.max_hp, unit.hp + float(data["amount"]))
					count += 1
		"fire_wall", "wall", "gravity", "poison", "dome", "ice":
			_add_zone(data, target)
		"necromancer":
			var ghost := _spawn_summon("wraith", target)
			ghost.raise_interval = float(data.interval) - _extra_ranks(data) * float(data.interval_reduction)
			ghost.data.heal_per_second = float(data.heal)
			ghost.data.attacks_per_second = 1.0
			_raise_skeletons(ghost, 3)
		"meteor":
			var delayed := data.duplicate(true)
			delayed["position"] = target
			delayed["remaining"] = float(data["delay"])
			_delayed_spells.append(delayed)
		_:
			return {"success": false, "message": "Неизвестный эффект карты"}
	var radius := float(data.get("radius", maxf(float(data.get("width", 60.0)), float(data.get("height", 60.0))) * 0.5))
	_spell_log(effect, "%s: целей — %d" % [data["name"], count] if count > 0 else str(data["name"]), target, radius)
	_check_end()
	return {"success": true, "message": "%s применена" % data["name"]}

func get_spell_visuals() -> Array:
	if finished:
		return []
	return _zones.duplicate(true) + _delayed_spells.duplicate(true)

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
	if not fire_trail.is_empty():
		_tick_fire(delta)
	_process_spell_effects(delta)
	if finished:
		return
	for index in range(rifts.size() - 1, -1, -1):
		rifts[index]["remaining"] = float(rifts[index]["remaining"]) - delta
		if float(rifts[index]["remaining"]) <= 0.0:
			rifts.remove_at(index)
	for unit in units:
		if unit.is_alive():
			unit.cooldown = maxf(0.0, unit.cooldown - delta)
			unit.special_cooldown = maxf(0.0, unit.special_cooldown - delta)
			unit.rise_remaining = maxf(0.0, unit.rise_remaining - delta)
			unit.stun_remaining = maxf(0.0, unit.stun_remaining - delta)
			unit.invulnerable_remaining = maxf(0.0, unit.invulnerable_remaining - delta)
			unit.taunt_remaining = maxf(0.0, unit.taunt_remaining - delta)
			unit.marked_remaining = maxf(0.0, unit.marked_remaining - delta)
			unit.control_immune_remaining = maxf(0.0, unit.control_immune_remaining - delta)
			unit.link_remaining = maxf(0.0, unit.link_remaining - delta)
			unit.haste_remaining = maxf(0.0, unit.haste_remaining - delta)
			unit.moving_remaining = maxf(0.0, unit.moving_remaining - delta)
			unit.slow_remaining = maxf(0.0, unit.slow_remaining - delta)
			if unit.burn_remaining > 0.0:
				unit.burn_remaining = maxf(0.0, unit.burn_remaining - delta)
				_apply_damage(unit, unit.burn_dps * delta, unit.burn_source_uid)
			if unit.link_remaining <= 0.0:
				unit.link_partner_uid = 0
			for special_id in unit.special_cooldowns:
				unit.special_cooldowns[special_id] = maxf(0.0, float(unit.special_cooldowns[special_id]) - delta)
		elif unit.revive_remaining > 0.0:
			unit.revive_remaining -= delta
			if unit.revive_remaining <= 0.0 and not _alive(allies).is_empty():
				_revive(unit)
	for unit in units.duplicate():
		if unit.is_alive() and unit.stun_remaining <= 0.0 and unit.rise_remaining <= 0.0:
			_process_special(unit)
	for unit in units.duplicate():
		if not unit.is_alive() or unit.stun_remaining > 0.0 or unit.rise_remaining > 0.0:
			continue
		var targets := _alive(enemies if unit.side == "ally" else allies)
		if targets.is_empty():
			continue
		var target := _select_target(unit, targets)
		if target == null:
			continue
		if unit.summon_kind == "wraith":
			_raise_skeletons(unit, 1)
			_try_heal(unit)
			continue
		if unit.data.id == "priest_light":
			var demon_in_range: bool = target.summon_kind == "abyss_demon" and unit.position.distance_to(target.position) <= unit.data.attack_range
			if unit.cooldown > 0.0 or (not demon_in_range and _priest_heal(unit)):
				continue
		unit.face_point(target.position)
		if _try_heal(unit):
			continue
		_hold_backline(unit)
		var distance: float = unit.position.distance_to(target.position)
		if distance <= unit.data.attack_range + float(BalanceData.get_data()["battle"]["attack_range_epsilon"]):
			_try_attack(unit, target)
		else:
			var travel: float = minf(distance - unit.data.attack_range, _movement_rate(unit) * delta)
			var previous: Vector2 = unit.position
			_move_unit(unit, target.position, travel)
			if unit.summon_kind == "abyss_demon" and previous != unit.position:
				fire_trail.append({"start":previous, "end":unit.position, "life":TRAIL_LIFE, "source":unit.uid})
			unit.moving_remaining = 0.2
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
	if unit.side == "ally":
		_process_ally_special(unit)
		return
	if unit.data.raw.has("enrage_threshold") and not unit.enraged and unit.health_ratio() < float(unit.data.raw["enrage_threshold"]):
		unit.enraged = true
		_log("enrage", "%s в ярости: скорость атаки ×%.1f" % [unit.data.display_name, float(unit.data.raw.get("enrage_attack_speed", 1.0))], unit.uid)
	if unit.special_cooldown > 0.0:
		return
	if unit.data.raw.has("aoe_interval"):
		var targets := _visible_targets(_alive(allies))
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
			WaveSystem.apply_power(summoned, enemy_power)
			enemies.append(summoned)
			units.append(summoned)
		unit.special_cooldown = float(unit.data.raw["summon_interval"])
		_log("summon", "%s: призвано врагов — %d" % [unit.data.display_name, count], unit.uid)

func _process_ally_special(unit: UnitInstance) -> void:
	if unit.has_special("taunt") and _special_ready(unit, "taunt"):
		var data := _special_data("taunt")
		var targets: Array = []
		for enemy in _alive(enemies):
			if unit.position.distance_to(enemy.position) <= float(data["radius"]) and enemy.control_immune_remaining <= 0.0:
				enemy.taunted_uid = unit.uid
				enemy.taunt_remaining = float(data["boss_duration"] if enemy.data.is_boss else data["duration"])
				targets.append(enemy)
		_set_special_cooldown(unit, "taunt", float(data["interval"]) if not targets.is_empty() else 1.0)
		if not targets.is_empty():
			_log("taunt", "Провокация: целей — %d" % targets.size(), unit.uid)
	if unit.has_special("volley") and _special_ready(unit, "volley"):
		var targets := _alive(enemies)
		if not targets.is_empty():
			var data := _special_data("volley")
			targets.sort_custom(func(first: UnitInstance, second: UnitInstance) -> bool: return _cluster_size(first) > _cluster_size(second))
			var shots := mini(int(data["shots"]), targets.size())
			for index in range(shots):
				var target: UnitInstance = targets[index]
				if not target.is_alive():
					continue
				for enemy in _alive(enemies):
					if enemy.position.distance_to(target.position) <= float(data["radius"]):
						_apply_damage(enemy, unit.data.damage * float(data["damage_ratio"]) * (1.0 + damage_bonus), unit.uid)
				_log("aoe", "Разрывной залп по %s" % target.data.display_name, unit.uid, target.uid)
			_set_special_cooldown(unit, "volley", float(data["interval"]))
		else:
			_set_special_cooldown(unit, "volley", 1.0)
	if unit.has_special("life_link") and _special_ready(unit, "life_link"):
		var candidates := _alive(allies).filter(func(ally: UnitInstance) -> bool: return ally.health_ratio() < 1.0)
		if candidates.size() >= 2:
			var data := _special_data("life_link")
			candidates.sort_custom(func(first: UnitInstance, second: UnitInstance) -> bool: return first.health_ratio() < second.health_ratio())
			var first: UnitInstance = candidates[0]
			var second: UnitInstance = candidates[1]
			first.link_partner_uid = second.uid
			second.link_partner_uid = first.uid
			first.link_remaining = float(data["duration"])
			second.link_remaining = float(data["duration"])
			_set_special_cooldown(unit, "life_link", float(data["interval"]))
			_log("link", "Живая связь: %s и %s" % [first.data.display_name, second.data.display_name], unit.uid)
		else:
			_set_special_cooldown(unit, "life_link", 1.0)
	if unit.has_special("healing_ring") and _special_ready(unit, "healing_ring"):
		var data := _special_data("healing_ring")
		var targets: Array = []
		for ally in _alive(allies):
			if unit.position.distance_to(ally.position) <= float(data["radius"]):
				ally.hp = minf(ally.data.max_hp, ally.hp + unit.data.heal_per_second * float(data["heal_multiplier"]))
				ally.haste_remaining = maxf(ally.haste_remaining, float(data["haste_duration"]))
				targets.append(ally.uid)
		_set_special_cooldown(unit, "healing_ring", float(data["interval"]))
		_log("heal", "Кольцо восстановления: целей — %d" % targets.size(), unit.uid, 0, targets)

func _tick_fire(delta: float) -> void:
	# Several segments under one foot still count as one fire.
	for target in _alive(enemies):
		var exposure := 0.0
		var owner := 0
		for segment in fire_trail:
			var contact := Geometry2D.get_closest_point_to_segment(target.position, segment.start, segment.end)
			if contact.distance_squared_to(target.position) <= TRAIL_RADIUS * TRAIL_RADIUS and segment.life > exposure:
				exposure = minf(segment.life, delta)
				owner = segment.source
				if exposure >= delta:
					break
		if exposure > 0.0:
			_apply_damage(target, TRAIL_DPS * exposure, owner)
	for segment in fire_trail:
		segment.life -= delta
	fire_trail = fire_trail.filter(func(segment): return segment.life > 0.000001)

func _extra_ranks(spell: Dictionary) -> int:
	return maxi(0, int(Services.run_state().spell_upgrades.get(spell.upgrade, 0)) - 1)

func _spawn_summon(kind: String, point: Vector2) -> UnitInstance:
	var actor := UnitInstance.summoned(kind, point)
	_push_out_of_walls(actor)
	allies.append(actor)
	units.append(actor)
	return actor

func _raise_skeletons(unit: UnitInstance, limit: int) -> void:
	if unit.special_cooldown > 0.0:
		return
	var bodies := units.filter(func(actor: UnitInstance) -> bool:
		return actor.can_revive() and not actor.data.is_boss and actor.revive_remaining <= 0.0
	)
	for index in mini(limit, bodies.size()):
		var body: UnitInstance = bodies.pop_at(Services.rng().index(bodies.size()))
		body.body_used = true
		unit.face_point(body.position)
		var skeleton := _spawn_summon("raised_bow" if body.data.attack_range >= 120.0 else "raised_guard", body.position)
		skeleton.summoner_uid = unit.uid
		var title := skeleton.data.display_name
		skeleton.set_progress(body.level, 0.0, INF)
		skeleton.data.display_name = title
		unit.summons_made += 1
		unit.special_cooldown = unit.raise_interval
		_log("summon", "Некромант поднимает скелета", unit.uid)

func _priest_heal(unit: UnitInstance) -> bool:
	var patient: UnitInstance
	for other in _alive(enemies):
		if other == unit or other.health_ratio() >= 1.0 or unit.position.distance_to(other.position) > unit.data.attack_range:
			continue
		if patient == null or other.health_ratio() < patient.health_ratio():
			patient = other
	if patient == null:
		return false
	unit.face_point(patient.position)
	unit.cooldown = 1.0 / _attack_rate(unit)
	unit.heals_made += 1
	var amount := minf(unit.data.damage, patient.data.max_hp - patient.hp)
	patient.hp += amount
	_log("heal", "Жрец Рассвета лечит: +%.1f HP" % amount, unit.uid, patient.uid)
	return true

func _try_heal(unit: UnitInstance) -> bool:
	if unit.side != "ally" or unit.data.heal_per_second <= 0.0 or unit.cooldown > 0.0:
		return false
	var candidates := _alive(allies).filter(func(ally: UnitInstance) -> bool:
		if unit.summon_kind == "wraith" and (ally.summoner_uid != unit.uid or unit.position.distance_to(ally.position) > unit.data.attack_range):
			return false
		return ally.health_ratio() < 1.0
	)
	if candidates.is_empty():
		return false
	candidates.sort_custom(func(first: UnitInstance, second: UnitInstance) -> bool: return first.health_ratio() < second.health_ratio())
	var target_count := 2 if unit.has_special("double_heal") else 1
	var amount := unit.data.heal_per_second * float(_spell_modifiers["healing"])
	unit.cooldown = 1.0 / _attack_rate(unit)
	unit.face_point(candidates[0].position)
	unit.heals_made += 1
	for index in range(mini(target_count, candidates.size())):
		var target: UnitInstance = candidates[index]
		target.hp = minf(target.data.max_hp, target.hp + amount)
		_log("heal", "%s лечит: +%d HP" % [unit.data.display_name, int(amount)], unit.uid, target.uid)
		if unit.has_special("cleanse"):
			_cleanse(target)
		if unit.has_special("echo") and unit.heals_made % int(_special_data("echo")["every"]) == 0:
			target.hp = minf(target.data.max_hp, target.hp + amount * float(_special_data("echo")["ratio"]))
			_log("echo", "Эхо лечения: +%d HP" % int(amount * float(_special_data("echo")["ratio"])), unit.uid, target.uid)
	return true

func _try_attack(unit: UnitInstance, target: UnitInstance) -> void:
	if unit.cooldown > 0.0:
		return
	unit.cooldown = 1.0 / _attack_rate(unit)
	unit.attacks_made += 1
	var amount := unit.data.damage * (1.0 + damage_bonus if unit.side == "ally" else 1.0)
	if unit.data.id == "priest_light" and target.summon_kind == "abyss_demon":
		amount *= 3.0
	if unit.side == "ally":
		if _rage_remaining > 0.0:
			amount *= float(_rage_data.get("damage", 1.0))
		var crit_chance := float(_spell_modifiers["crit_chance"])
		if crit_chance > 0.0 and Services.rng().randf() < crit_chance:
			amount *= float(_spell_modifiers["crit_multiplier"])
			_log("critical", "Критический удар: %s" % unit.data.display_name, unit.uid, target.uid)
	if unit.has_special("giant_slayer") and target.data.is_boss:
		amount *= 1.0 + float(_special_data("giant_slayer")["bonus"])
	if unit.has_special("backline_hunter") and _is_backline(target):
		amount *= 1.0 + float(_special_data("backline_hunter")["bonus"])
	if unit.has_special("execute"):
		var execute := _special_data("execute")
		if target.data.is_boss and target.health_ratio() < float(execute["boss_threshold"]):
			amount *= float(execute["boss_multiplier"])
		elif not target.data.is_boss and target.health_ratio() < float(execute["normal_threshold"]):
			amount = maxf(amount, (target.hp + target.shield_hp + 1.0) * 2.0 / maxf(0.05, 1.0 - _damage_armor(target, unit.uid)))
			_log("execute", "Добивание: %s" % target.data.display_name, unit.uid, target.uid)
	var dealt := _apply_damage(target, amount, unit.uid, true)
	_log("attack", "%s наносит %.1f урона" % [unit.data.display_name, dealt], unit.uid, target.uid)
	if unit.side != "ally":
		return
	var staff_type := _battle_staff_type(unit)
	if staff_type == "ice_staff" and target.is_alive():
		target.slow_remaining = maxf(target.slow_remaining, 2.5)
		_log("slow", "%s замедлен" % target.data.display_name, unit.uid, target.uid)
	elif staff_type == "fire_staff" and target.is_alive():
		target.burn_dps = maxf(target.burn_dps, amount * 0.35)
		target.burn_remaining = 4.0
		target.burn_source_uid = unit.uid
		_log("burn", "%s подожжен" % target.data.display_name, unit.uid, target.uid)
	if unit.has_special("battle_trance") and unit.health_ratio() < float(_special_data("battle_trance")["threshold"]):
		unit.hp = minf(unit.data.max_hp, unit.hp + dealt * float(_special_data("battle_trance")["lifesteal"]))
	if unit.has_special("echo") and unit.attacks_made % int(_special_data("echo")["every"]) == 0:
		_apply_damage(target, amount * float(_special_data("echo")["ratio"]), unit.uid)
		_log("echo", "Эхо атаки", unit.uid, target.uid)
	if unit.has_special("cleave"):
		var cleave := _special_data("cleave")
		var hit := 0
		for other in _alive(enemies):
			if other != target and other.position.distance_to(target.position) <= float(cleave["radius"]):
				_apply_damage(other, amount * float(cleave["damage_ratio"]), unit.uid)
				hit += 1
		if hit > 0:
			_log("aoe", "Рассечение: дополнительных целей — %d" % hit, unit.uid, target.uid)
	if unit.has_special("chain") and unit.attacks_made % int(_special_data("chain")["every"]) == 0:
		var chain := _special_data("chain")
		var chain_targets := _alive(enemies).filter(func(other: UnitInstance) -> bool: return other != target)
		chain_targets.sort_custom(func(first: UnitInstance, second: UnitInstance) -> bool: return first.position.distance_squared_to(target.position) < second.position.distance_squared_to(target.position))
		var ratios: Array = chain["ratios"]
		for index in range(mini(ratios.size(), chain_targets.size())):
			_apply_damage(chain_targets[index], amount * float(ratios[index]), unit.uid)
			_log("chain", "Цепная буря: %s" % chain_targets[index].data.display_name, unit.uid, chain_targets[index].uid)
	if unit.has_special("piercing"):
		var line_targets := _alive(enemies).filter(func(other: UnitInstance) -> bool: return other != target and other.position.x >= target.position.x - 5.0)
		line_targets.sort_custom(func(first: UnitInstance, second: UnitInstance) -> bool: return first.position.x < second.position.x)
		var ratios: Array = _special_data("piercing")["ratios"]
		for index in range(mini(ratios.size(), line_targets.size())):
			_apply_damage(line_targets[index], amount * float(ratios[index]), unit.uid)
			_log("pierce", "Пронзающая стрела", unit.uid, line_targets[index].uid)
	if unit.has_special("hunter_mark") and unit.attacks_made % int(_special_data("hunter_mark")["every"]) == 0 and target.is_alive() and target.control_immune_remaining <= 0.0:
		target.marked_remaining = float(_special_data("hunter_mark")["duration"])
		_log("mark", "Метка охотника: %s" % target.data.display_name, unit.uid, target.uid)
	if unit.has_special("knockback") and target.is_alive() and target.control_immune_remaining <= 0.0:
		var knockback := _special_data("knockback")
		if not target.data.is_boss:
			target.position += unit.facing_vector() * float(knockback["distance"])
		var delay := float(knockback["boss_delay"] if target.data.is_boss else knockback["delay"])
		target.cooldown += delay
		target.special_cooldown += delay
		_log("knockback", "Кинетическая стрела: задержка %.1f сек." % delay, unit.uid, target.uid)
	if unit.has_special("sunder") and target.is_alive() and target.control_immune_remaining <= 0.0:
		var sunder := _special_data("sunder")
		target.sunder_stacks = mini(int(sunder["max_stacks"]), target.sunder_stacks + 1)
		_log("sunder", "Сокрушение: зарядов — %d" % target.sunder_stacks, unit.uid, target.uid)
	if unit.has_special("stun"):
		var stun := _special_data("stun")
		if unit.attacks_made % int(stun["every"]) == 0 and target.is_alive() and target.control_immune_remaining <= 0.0:
			var duration := float(stun["boss_duration"] if target.data.is_boss else stun["duration"])
			target.stun_remaining = maxf(target.stun_remaining, duration)
			_log("stun", "%s оглушён на %.2f сек." % [target.data.display_name, duration], unit.uid, target.uid)
	if unit.has_special("rift") and unit.attacks_made % int(_special_data("rift")["every"]) == 0:
		var rift := _special_data("rift")
		rifts.append({"position": target.position, "remaining": float(rift["duration"]), "radius": float(rift["radius"]), "source": unit.uid})
		_log("rift", "Разлом под %s" % target.data.display_name, unit.uid, target.uid)

func _apply_damage(target: UnitInstance, amount: float, source_uid: int = 0, direct_attack: bool = false, skip_link: bool = false) -> float:
	if not target.is_alive() or target.invulnerable_remaining > 0.0:
		return 0.0
	if direct_attack and target.data.id == "guardian" and str(target.equipment.get("offhand", {}).get("type_id", "")) == "shield" and Services.rng().randf() < 0.2:
		_log("block", "%s блокирует атаку" % target.data.display_name, source_uid, target.uid)
		return 0.0
	var modified := amount
	if target.side == "enemy":
		if target.marked_remaining > 0.0:
			modified *= 1.0 + float(_special_data("hunter_mark")["damage_bonus"])
		if _inside_rift(target):
			modified *= 1.0 + float(_special_data("rift")["damage_bonus"])
	elif target.side == "ally":
		modified *= 1.0 - _living_wall_reduction(target)
		if not direct_attack and target.has_special("ward"):
			modified *= 1.0 - float(_special_data("ward")["reduction"])
	for zone in _zones:
		if zone["kind"] == "dome" and _inside_zone(target.position, zone):
			modified *= 1.0 - float(zone["reduction"])
			break
	if not skip_link and target.link_remaining > 0.0 and target.link_partner_uid > 0:
		var partner := _unit_by_uid(target.link_partner_uid)
		if partner != null and partner.is_alive():
			var share := float(_special_data("life_link")["share"])
			_apply_damage(partner, modified * share, source_uid, false, true)
			modified *= 1.0 - share
	var reduced := modified * (1.0 - _damage_armor(target, source_uid))
	if target.hp + target.shield_hp - reduced <= 0.0 and target.has_special("last_stand") and not target.last_stand_used:
		target.last_stand_used = true
		target.hp = 1.0
		target.shield_hp = 0.0
		target.invulnerable_remaining = float(_special_data("last_stand")["duration"])
		_log("last_stand", "Последний рубеж: %s выживает" % target.data.display_name, target.uid, target.uid)
		return 0.0
	var absorbed := minf(target.shield_hp, reduced)
	target.shield_hp -= absorbed
	var hp_damage := minf(target.hp, reduced - absorbed)
	target.hp = maxf(0.0, target.hp - hp_damage)
	if direct_attack and target.has_special("retribution"):
		var source := _unit_by_uid(source_uid)
		if source != null and source.is_alive() and source.data.attack_range <= 60.0 and source.position.distance_to(target.position) <= 100.0:
			_apply_damage(source, amount * float(_special_data("retribution")["ratio"]), target.uid)
			_log("retribution", "Возмездие: %.1f урона" % (amount * float(_special_data("retribution")["ratio"])), target.uid, source.uid)
	if not target.is_alive():
		_handle_death(target, source_uid)
	return absorbed + hp_damage

func _handle_death(target: UnitInstance, source_uid: int) -> void:
	if _defeated.has(target.uid):
		return
	_defeated.append(target.uid)
	_log("death", "%s погиб" % target.data.display_name, source_uid, target.uid)
	if target.side == "enemy":
		_grant_experience(float(target.data.raw.get("xp_reward", 0.0)))
		return
	if not target.summon_kind.is_empty():
		return
	if target.has_special("last_prayer"):
		var prayer := _special_data("last_prayer")
		var recipients := []
		for ally in _alive(allies):
			recipients.append(ally.uid)
			ally.hp = minf(ally.data.max_hp, ally.hp + ally.data.max_hp * float(prayer["heal_ratio"]))
			ally.shield_hp += ally.data.max_hp * float(prayer["shield_ratio"])
		_log("heal", "Последняя молитва %s" % target.data.display_name, target.uid, 0, recipients)
	if target.has_special("death_charge"):
		var charge := _special_data("death_charge")
		for enemy in _alive(enemies):
			if enemy.position.distance_to(target.position) <= float(charge["radius"]):
				_apply_damage(enemy, target.data.max_hp * float(charge["hp_ratio"]), target.uid)
		_log("aoe", "Посмертный заряд %s" % target.data.display_name, target.uid)
	for ally in _alive(allies):
		if ally.has_special("revive") and not ally.revive_used:
			ally.revive_used = true
			target.revive_remaining = float(_special_data("revive")["delay"])
			_log("revive", "Возвращение души: %s восстанет через %.1f сек." % [target.data.display_name, target.revive_remaining], ally.uid, target.uid)
			break

func _revive(unit: UnitInstance) -> void:
	_restore_fallen(unit, float(_special_data("revive")["hp_ratio"]))
	_log("revive", "%s возвращается в бой" % unit.data.display_name, unit.uid, unit.uid)

func _restore_fallen(unit: UnitInstance, ratio: float) -> void:
	unit.hp = unit.data.max_hp * ratio
	unit.revive_remaining = 0.0
	unit.burn_remaining = 0.0
	unit.burn_dps = 0.0
	unit.burn_source_uid = 0
	unit.slow_remaining = 0.0
	unit.taunted_uid = 0
	unit.shield_hp = 0.0
	unit.stun_remaining = 0.0
	unit.invulnerable_remaining = 0.0
	unit.taunt_remaining = 0.0
	unit.marked_remaining = 0.0
	unit.sunder_stacks = 0
	unit.link_partner_uid = 0
	unit.link_remaining = 0.0
	_defeated.erase(unit.uid)

func _apply_bastions() -> void:
	for unit in allies:
		if not unit.has_special("bastion"):
			continue
		var candidates := _alive(allies).filter(func(ally: UnitInstance) -> bool: return ally != unit)
		candidates.sort_custom(func(first: UnitInstance, second: UnitInstance) -> bool: return unit.position.distance_squared_to(first.position) < unit.position.distance_squared_to(second.position))
		var data := _special_data("bastion")
		for index in range(mini(int(data["targets"]), candidates.size())):
			var target: UnitInstance = candidates[index]
			target.shield_hp += unit.data.max_hp * float(data["shield_ratio"])
			_log("shield", "Оплот: щит %s" % target.data.display_name, unit.uid, target.uid)

func _apply_bulwarks() -> void:
	for unit in allies:
		if not unit.has_special("bulwark"):
			continue
		var data := _special_data("bulwark")
		var hit := 0
		for enemy in _alive(enemies):
			if enemy.control_immune_remaining > 0.0:
				continue
			if unit.position.distance_to(enemy.position) <= float(data["radius"]):
				enemy.taunted_uid = unit.uid
				enemy.taunt_remaining = maxf(enemy.taunt_remaining, float(data["duration"]))
				hit += 1
		if hit > 0:
			_log("taunt", "Оплот %s провоцирует целей — %d" % [unit.data.display_name, hit], unit.uid)

func _cleanse(target: UnitInstance) -> void:
	target.stun_remaining = 0.0
	target.taunt_remaining = 0.0
	target.marked_remaining = 0.0
	target.sunder_stacks = 0
	target.control_immune_remaining = float(_special_data("cleanse")["immunity"])
	_log("cleanse", "Очищение: %s" % target.data.display_name, target.uid, target.uid)

func _grant_experience(amount: float) -> void:
	var run_number := maxi(1, int(Services.run_state().run_number))
	var decay := float(BalanceData.get_data()["progression"].get("xp_run_decay", 1.0))
	var scaled_amount := amount * pow(decay, run_number - 1) * float(_spell_modifiers.get("experience", 1.0))
	for ally in _alive(allies):
		if not ally.summon_kind.is_empty():
			continue
		var levels: int = ally.gain_experience(scaled_amount)
		if levels > 0:
			_log("level_up", "%s: уровень %d — характеристики выросли, HP восстановлено" % [ally.data.display_name, ally.level], ally.uid)

func _hold_backline(unit: UnitInstance) -> void:
	if unit.summon_kind == "wraith" or unit.rise_remaining > 0.0:
		return
	if unit.side != "ally" or unit.data.id not in ["archer", "healer"]:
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
	if unit.side == "enemy":
		if unit.taunt_remaining > 0.0:
			var taunter := _unit_by_uid(unit.taunted_uid)
			if taunter != null and taunter.is_alive() and targets.has(taunter):
				return taunter
		targets = _visible_targets(targets)
		if unit.data.id == "priest_light":
			var demons := targets.filter(func(actor): return actor.summon_kind == "abyss_demon" and unit.position.distance_to(actor.position) <= unit.data.attack_range)
			if not demons.is_empty():
				targets = demons
	if targets.is_empty():
		return null
	if unit.side == "ally" and _battle_staff_type(unit) == "fire_staff":
		var unburned := targets.filter(func(candidate: UnitInstance) -> bool: return candidate.burn_remaining <= 0.0)
		if not unburned.is_empty():
			targets = unburned
	if unit.side == "ally" and unit.has_special("backline_hunter"):
		var backline := targets.filter(func(candidate: UnitInstance) -> bool: return _is_backline(candidate))
		if not backline.is_empty():
			targets = backline
		var farthest_hunter: UnitInstance = targets[0]
		for candidate in targets:
			if unit.position.distance_squared_to(candidate.position) > unit.position.distance_squared_to(farthest_hunter.position):
				farthest_hunter = candidate
		return farthest_hunter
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

func _visible_targets(targets: Array) -> Array:
	if targets.size() <= 1:
		return targets
	var visible := targets.filter(func(candidate: UnitInstance) -> bool: return not candidate.has_special("untargetable"))
	return visible if not visible.is_empty() else targets

func _battle_staff_type(unit: UnitInstance) -> String:
	var item: Variant = unit.equipment.get("weapon", {})
	if not item is Dictionary:
		return ""
	var type_id := str(item.get("type_id", ""))
	return type_id if type_id in ["ice_staff", "fire_staff"] else ""

func _attack_rate(unit: UnitInstance) -> float:
	var rate := unit.data.attacks_per_second
	if unit.side == "ally":
		rate *= float(_spell_modifiers["attack_speed"])
		if _rage_remaining > 0.0:
			rate *= float(_rage_data.get("attack_speed", 1.0))
	if unit.enraged:
		rate *= float(unit.data.raw.get("enrage_attack_speed", 1.0))
	if unit.haste_remaining > 0.0:
		rate *= 1.0 + float(_special_data("healing_ring")["haste"])
	if unit.has_special("battle_trance") and unit.health_ratio() < float(_special_data("battle_trance")["threshold"]):
		rate *= float(_special_data("battle_trance")["attack_speed"])
	return maxf(0.05, rate)

func _movement_rate(unit: UnitInstance) -> float:
	var rate := unit.data.speed
	if unit.side == "ally" and _rage_remaining > 0.0:
		rate *= float(_rage_data.get("speed", 1.0))
	for zone in _zones:
		if zone["kind"] in ["gravity", "ice"] and _inside_zone(unit.position, zone):
			rate *= float(zone["slow"])
	if unit.side == "enemy" and _inside_rift(unit):
		var rift := _special_data("rift")
		rate *= 1.0 - float(rift["boss_slow"] if unit.data.is_boss else rift["slow"])
	if unit.slow_remaining > 0.0:
		rate *= 0.65
	return rate

func _effective_armor(target: UnitInstance) -> float:
	var reduction := float(_special_data("sunder")["reduction"]) * target.sunder_stacks
	for zone in _zones:
		if zone["kind"] == "poison" and _inside_zone(target.position, zone):
			reduction += float(zone["armor_break"])
	var bonus := float(_spell_modifiers["armor"]) if target.side == "ally" else 0.0
	return clampf(target.data.armor + bonus - reduction, 0.0, 0.95)

func _damage_armor(target: UnitInstance, source_uid: int) -> float:
	var armor := _effective_armor(target)
	var source := _unit_by_uid(source_uid)
	if source != null and source.has_special("armor_breaker"):
		armor *= 1.0 - float(_special_data("armor_breaker")["pierce"])
	return clampf(armor, 0.0, 0.95)

func _is_backline(unit: UnitInstance) -> bool:
	return unit.data.attack_range >= 120.0 or str(unit.data.raw.get("target", "")) == "farthest_non_tank"

func _living_wall_reduction(target: UnitInstance) -> float:
	for wall in _alive(allies):
		if wall == target or not wall.has_special("living_wall") or wall.moving_remaining > 0.0:
			continue
		var data := _special_data("living_wall")
		if target.position.x < wall.position.x and wall.position.distance_to(target.position) <= float(data["radius"]):
			return float(data["reduction"])
	return 0.0

func _inside_rift(unit: UnitInstance) -> bool:
	for rift in rifts:
		if unit.position.distance_to(rift["position"]) <= float(rift["radius"]):
			return true
	return false

func _cluster_size(target: UnitInstance) -> int:
	var count := 0
	var radius := float(_special_data("volley")["radius"])
	for enemy in _alive(enemies):
		if enemy.position.distance_to(target.position) <= radius:
			count += 1
	return count

func _weakened_boss_data(source: UnitData, multiplier: float) -> UnitData:
	var weakened := UnitData.new()
	weakened.id = source.id
	weakened.display_name = source.display_name
	weakened.role = source.role
	weakened.side = source.side
	weakened.max_hp = maxf(1.0, roundf(source.max_hp * multiplier))
	weakened.damage = source.damage * multiplier
	weakened.attacks_per_second = source.attacks_per_second * multiplier
	weakened.attack_range = source.attack_range * multiplier
	weakened.speed = source.speed * multiplier
	weakened.heal_per_second = source.heal_per_second * multiplier
	weakened.armor = source.armor * multiplier
	weakened.color = source.color
	weakened.short = source.short
	weakened.is_boss = source.is_boss
	weakened.texture_id = source.texture_id
	weakened.raw = source.raw.duplicate(true)
	if weakened.raw.has("aoe_damage"):
		weakened.raw["aoe_damage"] = float(weakened.raw["aoe_damage"]) * multiplier
	return weakened

func _process_spell_effects(delta: float) -> void:
	_rage_remaining = maxf(0.0, _rage_remaining - delta)
	for index in range(_polymorphs.size() - 1, -1, -1):
		var effect: Dictionary = _polymorphs[index]
		var unit: UnitInstance = effect["unit"]
		effect["remaining"] = float(effect["remaining"]) - delta
		if not unit.is_alive() or float(effect["remaining"]) <= 0.0:
			if unit.is_alive():
				var ratio := unit.health_ratio()
				unit.data = effect["original"]
				unit.hp = maxf(1.0, unit.data.max_hp * ratio)
			_polymorphs.remove_at(index)
	for index in range(_delayed_spells.size() - 1, -1, -1):
		var spell: Dictionary = _delayed_spells[index]
		spell["remaining"] = float(spell["remaining"]) - delta
		if float(spell["remaining"]) > 0.0:
			continue
		_area_damage(spell["position"], float(spell["radius"]), float(spell["damage"]))
		if spell.get("summon_kind") == "abyss_demon":
			var demon := _spawn_summon("abyss_demon", spell.position)
			var ranks := _extra_ranks(spell)
			demon.data.max_hp += ranks * float(spell.hp_per_level)
			demon.hp = demon.data.max_hp
			demon.data.damage += ranks * float(spell.damage_per_level)
		else:
			_zones.append({"kind": "fire", "position": spell["position"], "radius": float(spell["radius"]), "remaining": float(spell["fire_duration"]), "duration": float(spell["fire_duration"]), "dps": float(spell["fire_dps"])})
		_spell_log("meteor_hit", "Метеорит достиг поля", spell["position"], float(spell["radius"]))
		_delayed_spells.remove_at(index)
	for index in range(_zones.size() - 1, -1, -1):
		var zone: Dictionary = _zones[index]
		zone["remaining"] = float(zone["remaining"]) - delta
		if float(zone["remaining"]) <= 0.0:
			_zones.remove_at(index)
			continue
		match str(zone["kind"]):
			"fire_wall", "fire", "poison":
				for unit in _alive(units):
					if _inside_zone(unit.position, zone):
						_apply_damage(unit, float(zone["dps"]) * delta)
			"gravity":
				for unit in _alive(units):
					if _inside_zone(unit.position, zone):
						var distance: float = unit.position.distance_to(zone["position"])
						if distance > 1.0:
							_move_unit(unit, zone["position"], minf(distance, float(zone["pull"]) * delta))
			"ice":
				for enemy in _alive(enemies):
					if _inside_zone(enemy.position, zone) and not zone["frozen"].has(enemy.uid) and zone["frozen"].size() < int(zone["freeze_count"]):
						zone["frozen"].append(enemy.uid)
						enemy.stun_remaining = maxf(enemy.stun_remaining, float(zone["freeze_duration"]))
	_check_end()

func _add_zone(data: Dictionary, target: Vector2) -> void:
	var zone := data.duplicate(true)
	zone["kind"] = str(data["effect"])
	zone["position"] = target
	zone["remaining"] = float(data["duration"])
	zone["frozen"] = []
	_zones.append(zone)

func _area_damage(center: Vector2, radius: float, amount: float) -> int:
	var hit := 0
	for unit in _alive(units):
		if unit.position.distance_to(center) <= radius:
			_apply_damage(unit, amount)
			hit += 1
	return hit

func _inside_zone(point: Vector2, zone: Dictionary) -> bool:
	if zone["kind"] in ["fire_wall", "wall"]:
		return _zone_rect(zone).has_point(point)
	return point.distance_to(zone["position"]) <= float(zone.get("radius", 0.0))

func _zone_rect(zone: Dictionary) -> Rect2:
	var dimensions := Vector2(float(zone["width"]), float(zone["height"]))
	return Rect2(zone["position"] - dimensions * 0.5, dimensions)

func _move_unit(unit: UnitInstance, destination: Vector2, travel: float) -> void:
	if travel <= 0.0 or unit.position.distance_squared_to(destination) < 0.001:
		return
	var motion := unit.position.direction_to(destination) * travel
	for zone in _zones:
		if zone["kind"] != "wall":
			continue
		var rect := _zone_rect(zone).grow(_collision_radius(unit))
		if rect.has_point(unit.position + motion):
			var vertical := -1.0 if unit.position.y <= rect.get_center().y else 1.0
			motion = Vector2(0.0, vertical * travel)
	unit.position += motion
	_push_out_of_walls(unit)

func _push_out_of_walls(unit: UnitInstance) -> void:
	for zone in _zones:
		if zone["kind"] != "wall":
			continue
		var rect := _zone_rect(zone).grow(_collision_radius(unit))
		if not rect.has_point(unit.position):
			continue
		var distances := [absf(unit.position.x - rect.position.x), absf(rect.end.x - unit.position.x), absf(unit.position.y - rect.position.y), absf(rect.end.y - unit.position.y)]
		var nearest := distances.find(distances.min())
		match nearest:
			0: unit.position.x = rect.position.x
			1: unit.position.x = rect.end.x
			2: unit.position.y = rect.position.y
			3: unit.position.y = rect.end.y

func _spell_log(kind: String, text: String, target: Vector2, radius: float) -> void:
	if not record_events:
		return
	var event := {"kind": "spell", "spell_kind": kind, "text": text, "time": elapsed, "source": 0, "target": 0, "position": target, "radius": radius}
	_pending_events.append(event)
	_full_log.append(event)

func _special_ready(unit: UnitInstance, special_id: String) -> bool:
	return float(unit.special_cooldowns.get(special_id, 0.0)) <= 0.0

func _set_special_cooldown(unit: UnitInstance, special_id: String, value: float) -> void:
	unit.special_cooldowns[special_id] = value

func _special_data(special_id: String) -> Dictionary:
	return BalanceData.get_data()["loot"]["specials"][special_id]

func _unit_by_uid(uid: int) -> UnitInstance:
	for unit in units:
		if unit.uid == uid:
			return unit
	return null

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
			_push_out_of_walls(unit)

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
		reason = "Армия уничтожена, призывы закончились"
		_log("defeat", reason)

func _log(kind: String, text: String, source_uid: int = 0, target_uid: int = 0, heal_targets: Array = []) -> void:
	if not record_events:
		return
	var event := {"kind": kind, "text": text, "time": elapsed, "source": source_uid, "target": target_uid}
	if not heal_targets.is_empty():
		event["heal_targets"] = heal_targets
	_pending_events.append(event)
	_full_log.append(event)

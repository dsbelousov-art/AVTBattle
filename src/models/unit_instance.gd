class_name UnitInstance
extends RefCounted

static var _next_uid: int = 1

var uid: int
var data: UnitData
var side: String
var hp: float
var position: Vector2
var cooldown: float = 0.0
var special_cooldown: float = 0.0
var enraged: bool = false
var level: int = 1
var experience: float = 0.0
var attack_direction: int = 0
var equipment: Dictionary = {}
var stun_remaining: float = 0.0
var attacks_made: int = 0
const RISE_TIME := 0.6
var rise_remaining := 0.0
var summon_kind := ""
var summons_made := 0
var summoner_uid := 0
var raise_interval := 3.0
var body_used := false
var heals_made: int = 0
var shield_hp: float = 0.0
var invulnerable_remaining: float = 0.0
var last_stand_used: bool = false
var sunder_stacks: int = 0
var taunt_remaining: float = 0.0
var taunted_uid: int = 0
var marked_remaining: float = 0.0
var revive_remaining: float = 0.0
var revive_used: bool = false
var control_immune_remaining: float = 0.0
var link_partner_uid: int = 0
var link_remaining: float = 0.0
var haste_remaining: float = 0.0
var moving_remaining: float = 0.0
var slow_remaining: float = 0.0
var burn_remaining: float = 0.0
var burn_dps: float = 0.0
var burn_source_uid: int = 0
var special_cooldowns: Dictionary = {}
var _special_ids: Dictionary = {}

func _init(unit_data: UnitData = null, spawn_position: Vector2 = Vector2.ZERO) -> void:
	if unit_data == null:
		return
	uid = _next_uid
	_next_uid += 1
	data = unit_data
	side = unit_data.side
	hp = data.max_hp
	position = spawn_position
	attack_direction = 0 if side == "ally" else 4
	special_cooldown = float(data.raw.get("aoe_interval", data.raw.get("summon_interval", 0.0)))

func can_revive() -> bool:
	return not is_alive() and summon_kind.is_empty() and not body_used

func is_alive() -> bool:
	return hp > 0.0

func health_ratio() -> float:
	return clampf(hp / data.max_hp, 0.0, 1.0)

func experience_ratio() -> float:
	return clampf(experience / float(experience_required()), 0.0, 1.0)

func experience_required() -> int:
	var progression: Dictionary = BalanceData.get_data()["progression"]
	return int(progression["xp_base"]) + int(progression["xp_step"]) * (level - 1)

func gain_experience(amount: float) -> int:
	if side != "ally" or not is_alive():
		return 0
	var max_level := _max_ally_level()
	if level >= max_level:
		experience = 0.0
		return 0
	experience += amount * float(BalanceData.get_data()["progression"]["xp_gain_multiplier"]) * _experience_multiplier()
	var levels_gained: int = 0
	while level < max_level and experience >= float(experience_required()):
		experience -= float(experience_required())
		_level_up()
		levels_gained += 1
	if level >= max_level:
		experience = 0.0
	return levels_gained

func set_progress(saved_level: int, saved_experience: float, saved_hp: float) -> void:
	var target_level := maxi(1, saved_level)
	if side == "ally":
		target_level = mini(target_level, _max_ally_level())
	while level < target_level:
		_level_up()
	_rebuild_stats()
	experience = clampf(saved_experience, 0.0, float(experience_required() - 1))
	hp = clampf(saved_hp, 0.0, data.max_hp)

func _max_ally_level() -> int:
	return maxi(1, int(BalanceData.get_data()["progression"].get("max_ally_level", 999)))

func _experience_multiplier() -> float:
	var loop := Engine.get_main_loop()
	if loop == null or not loop.root.has_node("RunState"):
		return 1.0
	return float(loop.root.get_node("RunState").experience_multiplier())

func set_equipment(items: Dictionary) -> void:
	var ratio := health_ratio()
	equipment = items.duplicate(true)
	_rebuild_stats()
	hp = clampf(data.max_hp * ratio, 0.0, data.max_hp)

func equipment_bonuses() -> Dictionary:
	var bonuses := {
		"damage_pct": 0.0,
		"hp_pct": 0.0,
		"attack_speed_pct": 0.0,
		"healing_pct": 0.0,
		"range_pct": 0.0,
		"speed_pct": 0.0,
		"armor": 0.0
	}
	for slot_id in equipment:
		var item: Variant = equipment[slot_id]
		if not item is Dictionary:
			continue
		var stats: Dictionary = item.get("stats", {})
		for stat_id in bonuses:
			if stat_id == "damage_pct" and str(item.get("type_id", "")) in ItemInstance.NO_DAMAGE_TYPES:
				continue
			bonuses[stat_id] = float(bonuses[stat_id]) + float(stats.get(stat_id, 0.0))
	return bonuses

func has_special(special_id: String) -> bool:
	return _special_ids.has(special_id)

func _cache_specials() -> void:
	_special_ids.clear()
	for slot_id in equipment:
		var item: Variant = equipment[slot_id]
		if item is Dictionary:
			var special_id := ItemInstance.new(item).special_id()
			if not special_id.is_empty():
				_special_ids[special_id] = true

func face_point(point: Vector2) -> void:
	if position.distance_squared_to(point) < 0.001:
		return
	var angle := position.angle_to_point(point)
	attack_direction = wrapi(roundi(angle / (PI / 4.0)), 0, 8)

func facing_vector() -> Vector2:
	return Vector2.from_angle(float(attack_direction) * PI / 4.0)

# Summons currently inherit the base stats of their matching combat role.
static func summoned(kind: String, at: Vector2) -> UnitInstance:
	var role := {"raised_guard":"guardian", "raised_bow":"archer", "abyss_demon":"lancer", "wraith":"archer"}
	var actor := UnitInstance.new(UnitData.new(role[kind], "ally"), at)
	actor.summon_kind = kind
	if kind in ["raised_guard", "raised_bow"]:
		actor.rise_remaining = RISE_TIME
	actor.data.display_name = {"raised_guard":"Скелет-воин", "raised_bow":"Скелет-лучник", "abyss_demon":"Демон", "wraith":"Призрак-некромант"}[kind]
	return actor

func clone() -> UnitInstance:
	var copy := UnitInstance.new(UnitData.new(data.id, side), position)
	copy.equipment = equipment.duplicate(true)
	copy.set_progress(level, experience, hp)
	copy.cooldown = cooldown
	copy.special_cooldown = special_cooldown
	copy.enraged = enraged
	copy.attack_direction = attack_direction
	copy.stun_remaining = stun_remaining
	copy.attacks_made = attacks_made
	copy.heals_made = heals_made
	copy.data.display_name = data.display_name
	copy.summon_kind = summon_kind
	copy.rise_remaining = rise_remaining
	copy.summons_made = summons_made
	copy.summoner_uid = summoner_uid
	copy.raise_interval = raise_interval
	copy.body_used = body_used
	copy.shield_hp = shield_hp
	copy.invulnerable_remaining = invulnerable_remaining
	copy.last_stand_used = last_stand_used
	copy.sunder_stacks = sunder_stacks
	copy.taunt_remaining = taunt_remaining
	copy.taunted_uid = taunted_uid
	copy.marked_remaining = marked_remaining
	copy.revive_remaining = revive_remaining
	copy.revive_used = revive_used
	copy.control_immune_remaining = control_immune_remaining
	copy.link_partner_uid = link_partner_uid
	copy.link_remaining = link_remaining
	copy.haste_remaining = haste_remaining
	copy.moving_remaining = moving_remaining
	copy.slow_remaining = slow_remaining
	copy.burn_remaining = burn_remaining
	copy.burn_dps = burn_dps
	copy.burn_source_uid = burn_source_uid
	copy.special_cooldowns = special_cooldowns.duplicate(true)
	return copy

func _level_up() -> void:
	level += 1
	_rebuild_stats()
	hp = data.max_hp

func is_armored_warrior() -> bool:
	return side == "ally" and data.id == "guardian" and level >= 3

func _rebuild_stats() -> void:
	_cache_specials()
	var rebuilt := UnitData.new(data.id, side)
	var progression: Dictionary = BalanceData.get_data()["progression"]
	for current_level in range(1, level):
		rebuilt.max_hp = roundf(rebuilt.max_hp * (1.0 + float(progression["hp_growth"])))
		rebuilt.damage *= 1.0 + float(progression["damage_growth"])
		rebuilt.attacks_per_second *= 1.0 + float(progression["attack_speed_growth"])
		rebuilt.speed *= 1.0 + float(progression["speed_growth"])
	var bonuses := equipment_bonuses()
	rebuilt.max_hp = roundf(rebuilt.max_hp * (1.0 + float(bonuses["hp_pct"])))
	rebuilt.damage *= 1.0 + float(bonuses["damage_pct"])
	rebuilt.attacks_per_second *= 1.0 + float(bonuses["attack_speed_pct"])
	rebuilt.heal_per_second *= 1.0 + float(bonuses["healing_pct"])
	rebuilt.attack_range *= 1.0 + float(bonuses["range_pct"])
	rebuilt.speed *= 1.0 + float(bonuses["speed_pct"])
	rebuilt.armor = clampf(rebuilt.armor + float(bonuses["armor"]), 0.0, 0.6)
	if has_special("bulwark"):
		var bulwark: Dictionary = BalanceData.get_data()["loot"]["specials"].get("bulwark", {})
		rebuilt.armor = clampf(rebuilt.armor + float(bulwark.get("armor", 0.0)), 0.0, 0.6)
	if is_armored_warrior():
		rebuilt.display_name = "Бронированный орк"
	if data.id == "healer":
		var staff_type := str(equipment.get("weapon", {}).get("type_id", ""))
		if staff_type == "ice_staff":
			rebuilt.display_name = "Ледяной шаман"
		elif staff_type == "fire_staff":
			rebuilt.display_name = "Огненный шаман"
	data = rebuilt

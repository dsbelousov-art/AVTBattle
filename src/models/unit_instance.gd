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
	experience += amount * float(BalanceData.get_data()["progression"]["xp_gain_multiplier"])
	var levels_gained: int = 0
	while experience >= float(experience_required()):
		experience -= float(experience_required())
		_level_up()
		levels_gained += 1
	return levels_gained

func set_progress(saved_level: int, saved_experience: float, saved_hp: float) -> void:
	var target_level := maxi(1, saved_level)
	while level < target_level:
		_level_up()
	experience = clampf(saved_experience, 0.0, float(experience_required() - 1))
	hp = clampf(saved_hp, 0.0, data.max_hp)

func face_point(point: Vector2) -> void:
	if position.distance_squared_to(point) < 0.001:
		return
	var angle := position.angle_to_point(point)
	attack_direction = wrapi(roundi(angle / (PI / 4.0)), 0, 8)

func facing_vector() -> Vector2:
	return Vector2.from_angle(float(attack_direction) * PI / 4.0)

func clone() -> UnitInstance:
	var copy := UnitInstance.new(UnitData.new(data.id, side), position)
	copy.set_progress(level, experience, hp)
	copy.cooldown = cooldown
	copy.special_cooldown = special_cooldown
	copy.enraged = enraged
	copy.attack_direction = attack_direction
	return copy

func _level_up() -> void:
	var progression: Dictionary = BalanceData.get_data()["progression"]
	level += 1
	data.max_hp = roundf(data.max_hp * (1.0 + float(progression["hp_growth"])))
	data.damage *= 1.0 + float(progression["damage_growth"])
	data.attacks_per_second *= 1.0 + float(progression["attack_speed_growth"])
	data.speed *= 1.0 + float(progression["speed_growth"])
	hp = data.max_hp

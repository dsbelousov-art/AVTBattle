class_name ChaosCore
extends RefCounted

enum Phase { PREPARATION, BATTLE, LOOT }

var rules: Dictionary
var value: int
var phase := Phase.PREPARATION
var _quiet_actions := 0
var _quiet_until := 0.0
var _multiplier := 1.0

func _init(initial: int = 0, balance: Dictionary = BalanceData.get_data()["chaos"]) -> void:
	rules = balance
	value = clampi(initial, 0, 100)

func rune() -> int:
	for index in range(rules.thresholds.size() - 1, 0, -1):
		if value >= rules.thresholds[index]:
			return index + 1
	return 1

func base_chance() -> float:
	var points: Array = rules.chance_percent
	var left: Array = points.front()
	for right in points.slice(1):
		if value <= right[0]:
			var weight := inverse_lerp(left[0], right[0], value)
			return lerpf(left[1], right[1], weight) / 100.0
		left = right
	return 1.0

func set_phase(next: Phase) -> void:
	if phase == next:
		return
	phase = next
	_reset_frequency()

func end_wave() -> void:
	value = maxi(0, value - int(rules.wave_decay))
	phase = Phase.PREPARATION
	_reset_frequency()

func _reset_frequency() -> void:
	_quiet_actions = 0
	_quiet_until = 0.0
	_multiplier = 1.0

func _after_event(seconds: float) -> void:
	if phase == Phase.PREPARATION:
		_quiet_actions = rules.preparation_quiet_actions
		_multiplier = 1.0 - rules.preparation_suppression
	elif phase == Phase.BATTLE:
		_quiet_until = seconds + rules.battle_quiet_seconds
		_multiplier *= 1.0 - rules.battle_suppression

func _gain(source: String, detail: Variant) -> int:
	match source:
		"summon":
			if detail is not int or detail < 1:
				return -1
			var gains: Array = rules.gain.summon
			return int(gains[mini(detail, gains.size() - 1)])
		"spell":
			var spells: Dictionary = rules.gain.spell
			if detail is int:
				return detail if detail >= spells.exceptional[0] and detail <= spells.exceptional[1] else -1
			if detail is not String or detail == "exceptional":
				return -1
			return int(spells.get(detail, -1))
		_:
			return int(rules.gain.get(source, -1))

## One action, including all simultaneous sources. Battle time is measured from phase start.
## Returns the pre-cost snapshot, or an empty dictionary for invalid input.
func resolve(action: Dictionary, roll: Callable, choose_scale: Callable,
		bonus: int = 0, seconds: float = 0.0, prepare_event: Callable = Callable()) -> Dictionary:
	var gain := bonus
	var coefficient := 0.0
	for source in action:
		var amount := _gain(source, action[source])
		if amount < 0:
			return {}
		coefficient = maxf(coefficient, rules.coefficients[source])
		gain += amount
	var previous := value
	value = clampi(value + gain, 0, 100)
	var chance := clampf(base_chance() * coefficient * _multiplier, 0.0, 1.0)
	if _quiet_actions > 0 or seconds < _quiet_until:
		chance = 0.0
	var result := {"value": value, "rune": rune(), "chance": chance, "scale": 0}
	if value == 100:
		result.chance = 1.0
		result.scale = rules.costs.size()
	elif chance > 0 and (chance == 1.0 or roll.call() < chance):
		var scale: Variant = choose_scale.call(value)
		if scale is not int or scale < 1 or scale > result.rune:
			value = previous
			return {}
		result.scale = scale
	if result.scale > 0:
		if not prepare_event.is_null():
			var event: Variant = prepare_event.call(result.scale)
			if event is not Dictionary or event.is_empty():
				value = previous
				return {}
			result.event = event
		value = maxi(0, value - int(rules.costs[result.scale - 1]))
		_after_event(seconds)
	elif _quiet_actions > 0 and not action.is_empty():
		_quiet_actions -= 1
	return result

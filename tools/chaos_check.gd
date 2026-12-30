extends SceneTree

const Core = preload("res://src/systems/chaos_core.gd")

var failures := 0
var rolls := 0

func _initialize() -> void:
	for test in [_example, _absolute, _preparation, _battle, _curve, _sources,
			_coefficients, _wave, _replay, _invalid_input, _missing_event]:
		rolls = 0
		if test.call() != true:
			_check(false, "Сценарий прерван")
	print("Chaos checks: %d failures" % failures)
	quit(1 if failures else 0)

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _roll() -> float:
	rolls += 1
	return 0.32

func _example() -> bool:
	var core := Core.new(73)
	var result := core.resolve({"reroll": true, "summon": 3}, _roll, func(_value): return 4, 3)
	_check(result.value == 83 and result.rune == 5, "73 + 2 + 5 + 3, пятая руна")
	_check(is_equal_approx(result.chance, 0.33) and rolls == 1, "Одна проверка с шансом 33%")
	_check(result.scale == 4 and core.value == 68, "Крупное событие расходует 15")
	return true

func _first(_value: int) -> int:
	return 1

func _absolute() -> bool:
	var core := Core.new(92)
	core.resolve({"spin": true}, _roll, _first)
	_check(core.value == 90, "Незначительное событие на пятой руне")
	var result := core.resolve({"reroll": true, "summon": 3}, _roll, _first, 3)
	_check(result.value == 100 and result.rune == 6 and result.chance == 1, "100 в затишье")
	_check(result.scale == 6 and core.value == 60 and rolls == 1, "Абсолютное без броска")
	return true

func _preparation() -> bool:
	var core := Core.new(92)
	core.resolve({"spin": true}, _roll, _first)
	var quiet := core.resolve({"spin": true}, _roll, _first)
	_check(quiet.chance == 0 and rolls == 1, "Одно действие затишья")
	for i in 2:
		var repeat := core.resolve({"spin": true}, _roll, _first)
		_check(is_equal_approx(repeat.chance, 0.08), "Подавление до смены фазы")
	return true

func _battle() -> bool:
	var core := Core.new(92)
	core.resolve({"spin": true}, _roll, _first)
	core.set_phase(Core.Phase.BATTLE)
	var first := core.resolve({"battle_tick": true}, func(): return 0.0, _first)
	_check(is_equal_approx(first.chance, 0.4), "Смена фазы снимает ограничения")
	var quiet := core.resolve({"spell": "weak"}, _roll, _first, 0, 4.99)
	_check(quiet.chance == 0 and core.value == 91 and rolls == 1, "Боевое затишье с приростом")
	for i in 4:
		var bonus := -1 if i == 0 else 2
		var event := core.resolve({"battle_tick": true}, func(): return 0.0, _first, bonus, 5.0 * (i + 1))
		_check(is_equal_approx(event.chance, [0.28, 0.196, 0.1372, 0.09604][i]), "Повтор в бою")
		_check(event.scale == 1, "Без лимита событий")
	core.set_phase(Core.Phase.LOOT)
	var chest := core.resolve({"chest": true}, _roll, _first, 2)
	_check(is_equal_approx(chest.chance, 0.4), "Сундук после смены фазы")
	return true

func _curve() -> bool:
	var points := {
		0: 0, 5: 0.0025, 10: 0.005, 20: 0.02, 30: 0.04, 40: 0.07, 50: 0.11,
		60: 0.16, 70: 0.22, 80: 0.30, 90: 0.40, 96: 0.50, 99: 0.55, 100: 1.0,
	}
	for amount in points:
		_check(is_equal_approx(Core.new(amount).base_chance(), points[amount]), "Шанс при %d" % amount)
	for index in 6:
		var threshold: int = [0, 20, 40, 60, 80, 100][index]
		_check(Core.new(threshold).rune() == index + 1, "Начало руны %d" % (index + 1))
		_check(Core.new(threshold - 1).rune() == maxi(1, index), "Перед порогом %d" % threshold)
		var core := Core.new(100 if index == 5 else 99)
		core.resolve({"spin": true}, _roll, func(_v): return index + 1)
		_check(core.value == [97, 94, 89, 84, 74, 60][index], "Расход по масштабу %d" % (index + 1))
	return true

func _sources() -> bool:
	for count in range(1, 7):
		var summon := Core.new().resolve({"summon": count}, _roll, _first)
		_check(summon.value == [0, 2, 5, 10, 15, 15][count - 1], "Призыв %d" % count)
	for spell in ["weak", "medium", "strong", 15, 18, 20]:
		var cast := Core.new().resolve({"spell": spell}, _roll, _first)
		_check(cast.value == {"weak": 3, "medium": 6, "strong": 10}.get(spell, spell), "Магия %s" % spell)
	for source in ["spin", "battle_tick", "chest"]:
		var empty := Core.new().resolve({source: true}, _roll, _first)
		_check(empty.value == 0 and empty.scale == 0, "Ноль при %s" % source)
	var item := Core.new().resolve({}, _roll, _first, 30)
	_check(item.value == 30 and item.chance == 0, "Предмет без действия")
	return true

func _coefficients() -> bool:
	var rules: Dictionary = BalanceData.get_data().chaos.duplicate(true)
	_check(rules.coefficients.size() == 6 and rules.battle_tick_seconds == 5, "Шесть источников и шаг боя")
	for key in rules.coefficients:
		_check(rules.coefficients[key] == 1, key)
	rules.coefficients.reroll = 0.25
	rules.coefficients.summon = 0.5
	rules.coefficients.spin = 3
	var combined := Core.new(73, rules).resolve({"reroll": true, "summon": 3}, _roll, _first, 3)
	_check(is_equal_approx(combined.chance, 0.165) and rolls == 1, "Максимум среди участников")
	return true

func _wave() -> bool:
	var core := Core.new(99)
	core.set_phase(Core.Phase.BATTLE)
	core.resolve({"battle_tick": true}, _roll, _first, 10, 10.0)
	_check(core.value == 60, "Переполнение")
	core.end_wave()
	_check(core.value == 55 and core.phase == Core.Phase.PREPARATION, "Перенос между волнами")
	_check(is_equal_approx(core.resolve({"spin": true}, _roll, _first).chance, 0.135), "Новая волна")
	core.resolve({"spin": true}, _roll, _first, -100)
	core.end_wave()
	_check(core.value == 0 and rolls == 1, "Нижняя граница без проверки")
	return true

func _sequence() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 44
	var core := Core.new(73)
	core.set_phase(Core.Phase.BATTLE)
	var results := []
	for tick in range(1, 21):
		results.append(core.resolve({"battle_tick": true}, rng.randf, _first, 2, tick * 5.0))
	return results

func _replay() -> bool:
	_check(_sequence() == _sequence(), "Повторяемость с одинаковым seed")
	var core := Core.new(99)
	core.set_phase(Core.Phase.BATTLE)
	core.resolve({"battle_tick": true}, _roll, _first, 0, 5.0)
	var absolute := core.resolve({"spell": "weak"}, _roll, _first, 0, 6.0)
	_check(absolute.scale == 6 and core.value == 60 and rolls == 1, "100 во время боевого затишья")
	return true

func _invalid_input() -> bool:
	var core := Core.new(90)
	_check(core.resolve({"spell": "exceptional"}, _roll, _first).is_empty(), "Нужна точная сила")
	_check(core.value == 90 and rolls == 0, "Некорректный источник отклонён до начисления")
	_check(core.resolve({"reroll": true}, _roll, func(_v): return 7).is_empty(), "Нет такого масштаба")
	_check(core.value == 90, "Нет списания при ошибке выбора")
	return true

func _missing_event() -> bool:
	var core := Core.new(92)
	core.resolve({"spin": true}, _roll, _first)
	var reject := func(_scale): return {}
	var failed := core.resolve({"spin": true}, _roll, _first, 10, 0.0, reject)
	_check(failed.is_empty() and core.value == 90, "Нет абсолютного события, откат прироста и расхода")
	var quiet := core.resolve({"spin": true}, _roll, _first)
	_check(quiet.chance == 0 and rolls == 1, "Ошибка сохраняет затишье")
	var normal := core.resolve({"reroll": true}, func(): return 0.0, _first, 0, 0.0, reject)
	_check(normal.is_empty() and core.value == 90, "Нет обычного события, оплата отменена")
	return true

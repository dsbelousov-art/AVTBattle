extends SceneTree

const Core = preload("res://src/systems/chaos_core.gd")
const Events = preload("res://src/systems/chaos_events.gd")
const Phase = Core.Phase

var failures := 0
var draws := []

func _initialize() -> void:
	for test in [_example, _distribution, _absolute, _invalid, _eligible, _empty_pool, _absolute_coverage]:
		if test.call() != true:
			_check(false, "Сценарий прерван")
	print("Chaos events: %d failures" % failures)
	quit(1 if failures else 0)

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _draw() -> float:
	if draws.is_empty():
		_check(false, "Лишний бросок")
		return 0.0
	return draws.pop_front()

func _fixture(id: String, phase: int, scale: int, category: String, effect: String) -> Dictionary:
	return {"id": id, "phase": phase, "scale": scale, "category": category, "effect": effect}

func _example() -> bool:
	var core := Core.new(73)
	var catalog := [_fixture("fixture_3", Phase.PREPARATION, 4, "unpredictable", "fixture_mutants")]
	var events := Events.new(core, catalog, _draw)
	draws = [0.32, 0.20, 0.70]
	var action := {"reroll": true, "summon": 3}
	var result := events.resolve(1, action, 3)
	_check(result.value == 83 and result.after == 68 and core.value == 68, "Расход 15 при пятой руне")
	_check(result.scale == 4 and result.event.id == "fixture_3", "Крупное непредсказуемое")
	_check(result.event.effect == {"mutants": 3} and draws.is_empty(), "Замена тройного призыва")
	_check(events.resolve(1, action, 3).is_empty() and core.value == 68, "Повтор действия")
	_check(events.resolve(2, {"spin": true}).chance == 0, "Затишье после события")
	return true

func _catalog() -> Array:
	var entries := []
	for phase in Phase.values():
		for scale in range(1, 7):
			for category in ["positive", "negative", "unpredictable"]:
				var id := "test_%d_%d_%s" % [phase, scale, category]
				entries.append(_fixture(id, phase, scale, category, "fixture_" + category))
	return entries

func _distribution() -> bool:
	var catalog := _catalog()
	var rows := [[100], [30, 70], [10, 30, 60], [5, 10, 30, 55], [5, 5, 10, 30, 50], [0, 0, 0, 0, 0, 100]]
	var core := Core.new()
	core.set_phase(Phase.LOOT)
	var events := Events.new(core, catalog, _draw)
	var serial := 0
	for level in [1, 19, 20, 39, 40, 59, 60, 79, 80, 99, 100]:
		for favor in ["base", "maximum"]:
			var scales := [0, 0, 0, 0, 0, 0]
			var categories := {"positive": 0, "negative": 0, "unpredictable": 0}
			for percentile in 100:
				core.value = level
				var sample := percentile / 100.0
				draws = [sample] if level == 100 else [0.0, sample, sample]
				serial += 1
				var result := events.resolve(serial, {"chest": true}, 0, 0.0, favor)
				_check(result.event.id == "test_2_%d_%s" % [result.scale, result.event.category], "Сундук")
				_check(draws.is_empty() and result.after == maxi(0, level - [2, 5, 10, 15, 25, 40][result.scale - 1]), "Оплата")
				scales[result.scale - 1] += 1
				categories[result.event.category] += 1
			var row: Array = rows[core.rules.thresholds.bsearch(level, false) - 1]
			_check(scales.slice(0, row.size()) == row, "Масштабы при %d" % level)
			var expected := [35, 35, 30] if favor == "base" else [55, 15, 30]
			_check(categories.values() == expected, "Категории %s при %d" % [favor, level])
	return true

func _absolute() -> bool:
	var core := Core.new(92)
	core.set_phase(Phase.BATTLE)
	var events := Events.new(core, _catalog(), _draw)
	draws = [0.0, 0.0, 0.0, 0.55]
	events.resolve(1, {"battle_tick": true}, 0, 5.0)
	var result := events.resolve(2, {"spell": "strong"}, 0, 6.0, "maximum")
	_check(result.scale == 6 and result.after == 60 and draws.is_empty(), "100 в боевом затишье")
	_check(result.event.effect == {"fixture_score": -1}, "Отрицательное при максимуме")
	_check(events.resolve(3, {"battle_tick": true}, 0, 10.99).chance == 0, "Новое затишье")
	return true

func _invalid() -> bool:
	var entry := _fixture("fixture", Phase.PREPARATION, 1, "positive", "fixture_positive")
	for change in [{"id": " "}, {"id": 2}, {"phase": 3}, {"scale": 0}, {"scale": 7}, {"scale": 6.0},
			{"category": "other"}, {"category": "negative"}, {"effect": "lose_run"},
			{"effect": "remove_army"}, {"effect": "block_campaign"}, {"effect": "erase_relic"},
			{"effect": "reset_progress"}, {"effect": "chain"}, {"extra": true}, {"requires": "a"},
			{"requires": ["a"], "excludes": ["a"]}, {"excludes": [1]}]:
		var broken := entry.merged(change, true)
		var core := Core.new(90)
		var events := Events.new(core, [broken], _draw)
		_check(events.resolve(1, {"spin": true}).is_empty() and core.value == 90, "Отклонить %s" % str(change))
	for catalog in [[entry, entry], [null], [{}], []]:
		var core := Core.new(90)
		var events := Events.new(core, catalog, _draw)
		_check(events.resolve(1, {"spin": true}).is_empty() and core.value == 90, "Ошибка каталога")
	var events := Events.new(Core.new(90), [entry], _draw)
	_check(events.resolve(1, {}, 10, 0.0, "guaranteed").is_empty(), "Запрет гарантии")
	return true

func _eligible() -> bool:
	var core := Core.new(99)
	var catalog := [
		_fixture("p", Phase.PREPARATION, 6, "positive", "fixture_positive"),
		_fixture("n", Phase.PREPARATION, 6, "negative", "fixture_negative"),
	]
	for id in ["missing", "excluded", "a", "b"]:
		var entry := _fixture(id, Phase.PREPARATION, 6, "unpredictable", "fixture_unpredictable")
		entry.requires = ["unknown"] if id == "missing" else ["ready"]
		entry.excludes = ["locked"] if id == "excluded" else ["blocked"]
		catalog.append(entry)
	var events := Events.new(core, catalog, _draw)
	draws = [0.99, 0.5]
	var result := events.resolve(5, {}, 1, 0.0, "base", ["ready", "locked", "advantage"])
	_check(result.event.id == "b" and events.fixture_score == 1, "Выбор из двух допустимых")
	_check(events.resolve(4, {}, 40).is_empty() and events.fixture_score == 1, "Устаревший номер")
	_check(core.value == 60 and draws.is_empty(), "Ни цепочки, ни повторного расхода")
	return true

func _empty_pool() -> bool:
	for initial in [80, 98]:
		var core := Core.new(initial)
		var catalog := _catalog()
		for entry in catalog:
			if entry.category == "negative":
				entry.excludes = ["blocked"]
		var events := Events.new(core, catalog, _draw)
		draws = [0.35] if initial == 98 else [0.0, 0.0, 0.35]
		var result := events.resolve(1, {"reroll": true}, 0, 0.0, "base", ["blocked"])
		_check(result.is_empty() and core.value == initial and events.fixture_score == 0, "Нет кандидатов")
		_check(draws.is_empty(), "Без повторного выбора")
		_check(events.resolve(2, {"spin": true}).is_empty(), "Нельзя обойти ожидающее событие")
		_check(events.resolve(1, {"reroll": true}, 1).is_empty(), "Смена источников при повторе")
		var retry := events.resolve(1, {"reroll": true})
		_check(retry.event.category == "negative" and events.fixture_score == -1, "Повтор после исправления")
	return true

func _absolute_coverage() -> bool:
	var core := Core.new(90)
	var entry := _fixture("p", Phase.PREPARATION, 6, "positive", "fixture_positive")
	var events := Events.new(core, [entry], _draw)
	draws = [0.1]
	var result := events.resolve(1, {}, 10)
	_check(result.is_empty() and core.value == 90, "Единственная категория гарантировала бы выигрыш")
	_check(draws.is_empty() and not events.repair_catalog([entry, entry]), "Отказ при повторе ID")
	_check(events.repair_catalog(_catalog()), "Загрузка исправленного набора")
	var retry := events.resolve(1, {}, 10)
	_check(retry.after == 60 and retry.event.category == "positive", "Восстановление без нового броска")
	return true

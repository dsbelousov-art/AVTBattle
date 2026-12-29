extends SceneTree

const Chest := preload("res://src/systems/round_chest.gd")
const LOW := {"minimum": "gray", "weights": {"gray": 1}}
const CLASSES := ["warrior"]
var failures := 0
var checks := 0


func _initialize() -> void:
	for test in [&"_campaign", &"_rolls", &"_selection", &"_bad_inputs"]:
		if call(test) != true:
			_check(false, "%s aborted" % test)
	print("Round chest: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _catalog() -> Array:
	var result := []
	for rarity in Chest.RARITIES:
		var weapon := {"id": "test_blade", "kind": "weapon", "class_id": "warrior", "rarity": rarity}
		result.append(weapon)
		result.append(weapon.duplicate())
		result.append({"id": "test_bow", "kind": "weapon", "class_id": "archer", "rarity": rarity})
		for i in range(6):
			result.append({"id": "test_%d" % i, "kind": "amulet", "rarity": rarity})
		for wave in [5, 10]:
			result.append({"id": "boss_%d" % wave, "kind": "amulet", "rarity": rarity, "boss_wave": wave})
	return result


func _campaign() -> bool:
	var rng := _rng(42)
	var catalog := _catalog()
	var total := 0
	for wave in range(1, 15):
		var boss := wave in [5, 10]
		var floor_rank := 0 if wave < 6 else (1 if wave < 11 else 2)
		var table := {"minimum": Chest.RARITIES[floor_rank], "weights": {"gray": 1}}
		var chest := Chest.new()
		var offer := chest.open(wave, 0, CLASSES, catalog, table, rng)
		var expected: String = {5: "blue", 10: "purple"}.get(wave, table.minimum)
		_check(offer.rarity == expected and offer.rolls == ["gray"], "floor %d" % wave)
		_check(offer.options.size() == (5 if boss else 3), "size %d" % wave)
		_check(offer.take == (2 if boss else 1), "limit %d" % wave)
		var ids := []
		var has_amulet := false
		for item in offer.options:
			_check(item.rarity == expected and item.id not in ids, "rarity or duplicate")
			_check(item.get("boss_wave", wave) == wave and item.id != "test_bow", "wrong pool")
			has_amulet = has_amulet or item.kind == "amulet"
			ids.append(item.id)
		_check(has_amulet and "test_blade" in ids, "required slots")
		if boss:
			_check("boss_%d" % wave in ids, "boss amulet")
		var reward := chest.confirm([0, 1] if boss else [0])
		_check(reward.keys() == ["items"] and reward.items.size() == offer.take, "items only")
		total += reward.items.size()
	_check(total == 16, "pre-final total")
	var final_chest := Chest.new()
	var state := rng.state
	var contract := final_chest.open(15, 2, [], [], {}, rng)
	_check(contract == {"contract": "AVT-34", "reward": "legendary_relic"}, "final handoff")
	_check(rng.state == state and final_chest.confirm([0]).has("error"), "no final grant")
	var restart := Chest.new().open(1, 0, CLASSES, catalog, LOW, rng)
	_check(restart.take == 1 and restart.rarity == "gray", "new run")
	return true


func _rolls() -> bool:
	var table := {"minimum": "gray", "weights": {"gray": 1, "purple": 1, "orange": 1}}
	var catalog := _catalog()
	for difficulty in range(3):
		var offer := Chest.new().open(4, difficulty, CLASSES, catalog, table, _rng(42))
		var expected := ["orange", "purple", "orange"].slice(0, difficulty + 1)
		_check(offer.rolls == expected and offer.rarity == "orange", "visible rolls and best")
		_check(offer == Chest.new().open(4, difficulty, CLASSES, catalog, table, _rng(42)), "seed")
		for item in offer.options:
			_check(item.rarity == offer.rarity, "one rarity")
	var high := {"weights": {"orange": 1}}
	_check(Chest.new().open(10, 1, CLASSES, catalog, high, _rng(1)).rarity == "orange", "above floor")
	var rng := _rng(17)
	for i in range(32):
		var offer := Chest.new().open(9, 2, CLASSES, catalog, table, rng)
		var ranks: Array = offer.rolls.map(func(roll): return Chest.RARITIES.find(roll))
		_check(offer.rarity == Chest.RARITIES[ranks.max()], "best of three")
	return true


func _selection() -> bool:
	var catalog := _catalog()
	var before := catalog.duplicate(true)
	for wave in [4, 5, 10, 14]:
		var chest := Chest.new()
		var rng := _rng(98)
		var base := Chest.new().open(wave, 2, CLASSES, catalog, LOW, _rng(98))
		var offer := chest.open(wave, 2, CLASSES, catalog, LOW, rng, 2)
		_check(offer.options.size() == base.options.size() + 2 and offer.take == base.take, "meta")
		_check(offer.rolls == base.rolls and offer.rarity == base.rarity, "same rolls")
		var state := rng.state
		var last: int = offer.options.size() - 1
		var expected: Array = offer.options.duplicate(true)
		offer.options[0].id = "changed"
		_check(chest.open(wave, 2, CLASSES, catalog, LOW, rng, 2).options == expected, "snapshot")
		_check(state == rng.state, "no reroll")
		for invalid in [[], [0, 0], [-1], [last + 1], ["1"], [0, 1, 2]]:
			_check(chest.confirm(invalid).has("error"), "invalid selection")
		var indices := [last, 0] if base.take == 2 else [last]
		var chosen := chest.confirm(indices)
		_check(chosen.items == ([expected[last], expected[0]] if base.take == 2 else [expected[last]]), "exact choice")
		_check(chest.confirm(indices) == {"error": "already_confirmed"}, "repeat")
	_check(catalog == before, "catalog unchanged")
	return true


func _bad_inputs() -> bool:
	var catalog := _catalog()
	var rng := _rng(123)
	var chest := Chest.new()
	for wave in [0, 16]:
		_check(chest.open(wave, 0, CLASSES, catalog, LOW, rng).has("error"), "wave")
	for difficulty in [-1, 3]:
		_check(chest.open(1, difficulty, CLASSES, catalog, LOW, rng).has("error"), "difficulty")
	_check(chest.open(1, 0, CLASSES, catalog, LOW, rng, -1).has("error"), "negative meta")
	_check(chest.open(1, 0, CLASSES, catalog, {"weights": {"gray": 1}}, rng).has("error"), "missing floor")
	for table in [{}, {"minimum": "gray", "weights": {"blue": 0}}, {"minimum": "gray", "weights": {"gray": -1}}]:
		_check(chest.open(1, 0, CLASSES, catalog, table, rng).has("error"), "weights")
	_check(chest.open(4, 0, [], catalog, LOW, rng).has("error"), "missing class")
	_check(chest.open(4, 0, CLASSES, catalog, LOW, rng, 5).has("error"), "short pool")
	var ordinary := catalog.filter(func(item): return not item.has("boss_wave"))
	_check(chest.open(5, 0, CLASSES, ordinary, LOW, rng).has("error"), "missing trophy")
	_check(chest.confirm([0]).has("error"), "no partial offer")
	return true

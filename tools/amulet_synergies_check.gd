extends SceneTree

const Synergies = preload("res://src/systems/amulet_synergies.gd")

# Synthetic IDs and magnitudes exercise the resolver without shipping a catalog.
const PROFILES := {
	"a": {
		"gray": {"personal": 1, "army": 2, "copies": 2},
		"green": {"personal": 2, "army": 4, "extra": 1},
		"blue": {"extra": 1, "personal": 99},
		"purple": {"extra": 3, "personal": 4, "last": 1},
		"orange": {"last": 1},
	},
	"b": {"gray": {"army": 3, "persistent": 1}},
}

var failed := 0
var checks := 0
var discoveries := {}
var events := []


func _initialize() -> void:
	for test in [_rarity, _replacement, _casualties, _secrets, _empty_slots]:
		if test.call() != true:
			failed += 1
			push_error("Test interrupted: %s" % test.get_method())
	print("Amulet synergies: %d checks, %d failed" % [checks, failed])
	quit(1 if failed else 0)


func _resolver():
	var rules := {
		"personal": {"kind": "personal"},
		"army": {"kind": "army"},
		"copies": {"kind": "stack", "cap": 5},
		"extra": {"kind": "personal"},
		"last": {"kind": "personal", "condition": func(unit, _army): return unit.weapon == "w"},
		"persistent": {"kind": "personal", "persist_on_death": true},
		"pair": {"kind": "set", "requires": ["a", "b"], "value": 7},
		"hidden": {"kind": "set", "requires": ["a", "b"], "value": 8, "secret": true},
	}
	return Synergies.new(PROFILES, rules, discoveries, _record)


func _record(id: String) -> void:
	discoveries[id] = true
	events.append(id)


func _unit(id: int, type_id: String, quality := "gray") -> Dictionary:
	return {"id": id, "alive": true, "weapon": "w", "amulet": {"type_id": type_id, "quality": quality}}


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(label)


func _rarity() -> bool:
	var resolver = _resolver()
	var unit := _unit(1, "a")
	var expected := [
		{"personal": {1: 1.0}},
		{"personal": {1: 2.0}},
		{"personal": {1: 2.0}, "extra": {1: 1.0}},
		{"personal": {1: 4.0}, "extra": {1: 3.0}},
		{"personal": {1: 4.0}, "extra": {1: 3.0}, "last": {1: 1.0}},
	]
	for i in Synergies.QUALITIES.size():
		unit.amulet.quality = Synergies.QUALITIES[i]
		var actual: Dictionary = resolver.preview([unit])
		actual.erase("army")
		actual.erase("copies")
		_check(actual == expected[i], unit.amulet.quality)
	unit.weapon = "other"
	_check(not resolver.preview([unit]).has("last"), "weapon condition")
	return true


func _replacement() -> bool:
	var resolver = _resolver()
	var army := [_unit(1, "a"), _unit(2, "a", "green"), _unit(3, "b")]
	var original := army.duplicate(true)
	var before: Dictionary = resolver.preview(army)
	_check(before.personal == {1: 1.0, 2: 2.0}, "independent owners")
	_check(before.army == {"value": 4.0, "source": 2, "suppressed": [1, 3]}, "strongest")
	_check(before.copies.value == 4, "below cap")
	_check(army == original, "read-only preview")
	var proposed := army.duplicate(true)
	proposed[2].amulet = _unit(3, "a", "green").amulet
	var forecast: Dictionary = resolver.preview(proposed)
	_check(forecast.army.suppressed == [1, 3], "equal bonuses do not stack")
	_check(forecast.copies.value == 5, "limited copies")
	_check(not forecast.has("pair"), "replacement breaks set")
	army[2].amulet = proposed[2].amulet
	_check(resolver.recalculate_battle(army) == forecast, "preview equals combat")
	_check(resolver.recalculate_battle([]).is_empty(), "empty army")
	return true


func _casualties() -> bool:
	var resolver = _resolver()
	var army := [_unit(1, "a"), _unit(2, "a", "green"), _unit(3, "b"), _unit(4, "b")]
	var initial: Dictionary = resolver.recalculate_battle(army)
	_check(initial.pair == {"value": 7, "sources": [1, 2, 3, 4]}, "one set per army")
	army[1].alive = false
	var result: Dictionary = resolver.recalculate_battle(army)
	_check(result.personal == {1: 1.0} and result.copies.value == 2, "remove owner")
	_check(result.army.value == 3 and result.has("pair"), "fallback and spare set member")
	_check(result.pair.sources == [1, 3, 4], "only living set members")
	army[2].alive = false
	army[3].alive = false
	result = resolver.recalculate_battle(army)
	_check(result.army.value == 2 and not result.has("pair"), "broken set")
	_check(result.persistent == {3: 1.0, 4: 1.0}, "explicit exception")
	for unit in army:
		unit.alive = true
	_check(resolver.recalculate_battle(army) == initial, "revival without accumulation")
	return true


func _secrets() -> bool:
	var resolver = _resolver()
	var army := [_unit(1, "a"), _unit(2, "b")]
	var visible: Dictionary = resolver.preview(army)
	_check(visible.has("pair") and not visible.has("hidden"), "secret hidden in preview")
	_check(not resolver.confirm_activation("hidden"), "preview cannot arm secret")
	var battle: Dictionary = resolver.recalculate_battle(army)
	_check(battle.has("hidden") and events.is_empty(), "eligibility alone")
	battle.erase("hidden")
	_check(battle == visible, "public preview matches battle")
	army[1].alive = false
	resolver.recalculate_battle(army)
	_check(not resolver.confirm_activation("hidden"), "inactive secret")
	army[1].alive = true
	resolver.recalculate_battle(army)
	resolver.preview([])
	_check(not resolver.confirm_activation("pair"), "ordinary effect")
	_check(resolver.confirm_activation("hidden"), "actual activation")
	resolver.recalculate_battle(army)
	_check(not resolver.confirm_activation("hidden") and events == ["hidden"], "one event")
	var next_run = _resolver()
	_check(next_run.preview(army) == next_run.recalculate_battle(army), "known in next run")
	_check(not next_run.confirm_activation("hidden") and events.size() == 1, "retained discovery")
	return true


func _empty_slots() -> bool:
	var resolver = _resolver()
	var empty := _unit(1, "a")
	empty.amulet = {}
	var army := [empty, _unit(2, "b"), _unit(3, "unknown"), _unit(4, "a", "unknown")]
	_check(resolver.preview(army) == resolver.preview([army[1]]), "ignore incomplete equipment")
	army[1].alive = false
	_check(resolver.recalculate_battle(army) == {"persistent": {2: 1.0}}, "no living owners")
	return true

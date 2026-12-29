extends SceneTree

const WeaponEffects := preload("res://src/systems/demo_weapon_effects.gd")
# Только тестовые входы. Числа позволяют различить источники прибавки.
const CASES := [
	["guardian", "sword"], ["guardian", "mace"], ["guardian", "axe"],
	["archer", "bow"], ["archer", "heavy_bow"], ["archer", "dagger"],
	["healer", "shaman_staff"], ["healer", "fire_staff"], ["healer", "ice_staff"],
	["lancer", "scimitar"], ["lancer", "pike"], ["lancer", "lasso"]
]
const QUALITIES := ["gray", "green", "blue", "purple", "orange"]

# Минимальная подмена двух вызовов AVT-38. Валидация экземпляров остаётся у слота.
class FixtureSlot:
	func can_equip(unit_id: String, slot: String, item: Dictionary) -> bool:
		return slot == "weapon" and [unit_id, item.type_id] in CASES

	func effect_level(item: Dictionary) -> int:
		return maxi(0, QUALITIES.find(item.quality) - 1)

var passed := 0
var failed := 0
var weapons: RefCounted

func _initialize() -> void:
	var profiles := {}
	for pair in CASES:
		var id: String = pair[1]
		profiles[id] = {
			"innate": {"stats": {"damage": 1}, "effects": [id]},
			"suffixes": {
				"fixture_stat": {"stats": {"damage": 2}},
				"fixture_special": {"effects": ["fixture_proc"]}
			},
			"levels": {
				1: {"effects": ["fixture_I"]},
				2: {"effects": ["fixture_II"]},
				3: {"effects": ["fixture_III"]}
			}
		}
	profiles.axe["vs_armor"] = {"stats": {"damage": 4}}
	weapons = WeaponEffects.new(FixtureSlot.new(), profiles)
	for test in [_matrix, _turns, _targets, _swap, _incomplete]:
		if test.call() != true:
			_check(false, "%s interrupted" % test.get_method())
	print("Demo weapon effects: %d passed, %d failed" % [passed, failed])
	quit(1 if failed else 0)

func _fighter(id: String) -> Dictionary:
	return {
		"id": id, "stats": {"damage": 10, "speed": 3},
		"mode": "ranged" if id in ["archer", "healer"] else "melee",
		"action": "heal" if id == "healer" else "attack",
		"equipment": {"amulet": {"uid": 99}}
	}

func _equip(fighter: Dictionary, id: String, quality := "gray", suffix := "") -> void:
	fighter.equipment.weapon = {
		"uid": 1, "type_id": id, "quality": quality, "suffix": suffix, "is_relic": false
	}

func _matrix() -> bool:
	for pair in CASES:
		var fighter := _fighter(pair[0])
		var id: String = pair[1]
		for quality in QUALITIES:
			var label := "%s %s" % [id, quality]
			var suffix := "" if quality == "gray" else "fixture_stat"
			_equip(fighter, id, quality, suffix)
			var result: Dictionary = weapons.resolve(fighter, {})
			var expected := [id]
			match quality:
				"blue": expected.append("fixture_I")
				"purple": expected.append("fixture_II")
				"orange": expected.append("fixture_III")
			_check(result.effects == expected, label + " innate and fixed effect")
			_check(result.stats.damage == (11 if quality == "gray" else 13), label + " stat")
			_check(result.mode == ("melee" if id == "dagger" else fighter.mode), label + " range")
			var attacks := id in ["fire_staff", "ice_staff"]
			_check(result.action == ("attack" if attacks else fighter.action), label + " action")
			_check(weapons.resolve(fighter, {}) == result, label + " repeat")
			if quality in ["blue", "purple", "orange"]:
				_equip(fighter, id, quality, "fixture_special")
				var special: Dictionary = weapons.resolve(fighter, {})
				_check(special.effects == [id, "fixture_proc", expected[1]], label + " special")
				_check(special.stats.damage == 11, label + " stat removed")
	return true

# Один ход тестового бойца. Враг доступен для выстрела, союзник ранен.
func _turn(fighter: Dictionary, in_melee: bool, wounded: bool) -> String:
	var decision: Dictionary = weapons.resolve(fighter, {})
	if wounded and decision.action == "heal":
		return "heal_ally"
	if decision.mode == "melee" and not in_melee:
		return "approach"
	return "attack_enemy"

func _turns() -> bool:
	var archer := _fighter("archer")
	_equip(archer, "bow")
	_check(_turn(archer, false, false) == "attack_enemy", "bow shoots")
	_equip(archer, "dagger")
	_check(_turn(archer, false, false) == "approach", "dagger approaches")
	_check(_turn(archer, true, false) == "attack_enemy", "dagger strikes")
	archer.equipment.erase("weapon")
	_check(_turn(archer, false, false) == "attack_enemy", "range restored")
	var healer := _fighter("healer")
	for staff in ["fire_staff", "ice_staff"]:
		_equip(healer, "shaman_staff")
		_check(_turn(healer, false, true) == "heal_ally", "healing available")
		_equip(healer, staff)
		_check(_turn(healer, false, true) == "attack_enemy", staff + " ignores wound")
		healer.equipment.erase("weapon")
		_check(_turn(healer, false, true) == "heal_ally", staff + " healing restored")
	return true

func _targets() -> bool:
	var archer := _fighter("archer")
	var guardian := _fighter("guardian")
	var lancer := _fighter("lancer")
	for quality in QUALITIES:
		var suffix := "" if quality == "gray" else "fixture_stat"
		_equip(archer, "heavy_bow", quality, suffix)
		_equip(guardian, "axe", quality, suffix)
		_equip(lancer, "lasso", quality, suffix)
		for covered in [true, false]:
			for far in [true, false]:
				var shot: Dictionary = weapons.resolve(archer, {"in_cover": covered, "far_target": far})
				_check(shot.leave_cover == (covered and far), quality + " heavy bow")
		var base_damage := 11 if quality == "gray" else 13
		for target in [{"armored": true}, {"heavy": true}, {"is_boss": true}, {"armored": true, "is_boss": true}, {}]:
			var hit: Dictionary = weapons.resolve(guardian, target)
			var bonus := 0 if target.is_empty() else 4
			_check(hit.stats.damage == base_damage + bonus, quality + " axe " + str(target))
		_check(weapons.resolve(lancer, {}).control == "pull", quality + " ordinary")
		_check(weapons.resolve(lancer, {"is_boss": true}).control == "slow", quality + " boss")
	return true

func _swap() -> bool:
	var context := {"in_cover": true, "far_target": true, "armored": true, "is_boss": true}
	var alternatives := {
		"guardian": ["sword", "mace"], "archer": ["bow", "heavy_bow"],
		"healer": ["shaman_staff", "fire_staff"], "lancer": ["pike", "scimitar"]
	}
	for pair in CASES:
		var fighter := _fighter(pair[0])
		var original := fighter.duplicate(true)
		var base: Dictionary = weapons.resolve(fighter, context)
		_equip(fighter, pair[1], "orange", "fixture_special")
		var old: Dictionary = weapons.resolve(fighter, context)
		_check(old.effects.has("fixture_III"), pair[1] + " equipped")
		var choices: Array = alternatives[pair[0]]
		var next_id: String = choices[1] if choices[0] == pair[1] else choices[0]
		_equip(fighter, next_id)
		var replacement: Dictionary = weapons.resolve(fighter, context)
		_check(replacement.effects == [next_id], pair[1] + " replaced")
		_check(replacement.stats.damage == 11, pair[1] + " bonus cleared")
		_check(replacement.mode == fighter.mode, pair[1] + " mode reset")
		_check(replacement.action == ("attack" if next_id == "fire_staff" else fighter.action), pair[1] + " action reset")
		_check(replacement.leave_cover == (next_id == "heavy_bow") and replacement.control == "", pair[1] + " target reset")
		fighter.equipment.erase("weapon")
		_check(weapons.resolve(fighter, context) == base, pair[1] + " removed")
		_check(fighter == original, pair[1] + " intact")
	return true

func _incomplete() -> bool:
	var fighter := _fighter("archer")
	_equip(fighter, "axe")
	_check(weapons.resolve(fighter, {}).is_empty(), "wrong class")
	_equip(fighter, "bow", "green", "missing")
	_check(weapons.resolve(fighter, {}).is_empty(), "missing suffix")
	var partial := WeaponEffects.new(FixtureSlot.new(), {"bow": {"innate": {}, "suffixes": {"x": {}}}})
	_equip(fighter, "bow", "blue", "x")
	_check(partial.resolve(fighter, {}).is_empty(), "missing level")
	return true

func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		push_error(label)

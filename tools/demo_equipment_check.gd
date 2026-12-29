extends SceneTree

# Только тестовые признаки. Ни один идентификатор суффикса не задаёт боевой эффект.
const LEVELS := {"gray": 0, "green": 0, "blue": 1, "purple": 2, "orange": 3}
const BOSSES := ["test_boss_5", "test_boss_10"]

var rules: DemoEquipment
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var suffixes := {}
	for weapons in DemoEquipment.WEAPONS.values():
		for weapon in weapons:
			suffixes[weapon] = {"test_stat": "stat", "test_special": "special", "test_" + weapon: "stat"}
	var amulets := {}
	for index in 12:
		amulets["test_amulet_%d" % index] = false
	for boss in BOSSES:
		amulets[boss] = true
	rules = DemoEquipment.new(suffixes, amulets)
	var matrix_ok := _matrix(amulets)
	var invalid_ok := _invalid_items()
	var save_ok := _round_trip()
	print("AVT-38: %d checks, %d failures" % [checks, failures])
	quit(0 if matrix_ok and invalid_ok and save_ok and failures == 0 else 1)

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)

func _item(uid: int, type_id: String, quality: String, suffix: String = "", relic: bool = false) -> Dictionary:
	return {"uid": uid, "type_id": type_id, "quality": quality, "suffix": suffix, "is_relic": relic}

func _matrix(amulets: Dictionary) -> bool:
	var owners := {
		"sword": "guardian", "mace": "guardian", "axe": "guardian",
		"bow": "archer", "heavy_bow": "archer", "dagger": "archer",
		"shaman_staff": "healer", "fire_staff": "healer", "ice_staff": "healer",
		"scimitar": "lancer", "pike": "lancer", "lasso": "lancer"
	}
	for type_id in owners:
		for quality in LEVELS:
			var weapon := _item(1, type_id, quality, "" if quality == "gray" else "test_" + type_id)
			for unit_id in DemoEquipment.WEAPONS:
				var allowed := rules.can_equip(unit_id, "weapon", weapon)
				_check(allowed == (unit_id == owners[type_id]), str([unit_id, weapon]))
			_check(rules.effect_level(weapon) == LEVELS[quality], str(weapon))
			_check(not rules.can_equip(owners[type_id], "amulet", weapon), "weapon in amulet")
			weapon.suffix = "test_special"
			_check(rules.valid_item(weapon) == (LEVELS[quality] > 0), str(weapon))
			weapon.suffix = ""
			_check(rules.valid_item(weapon) == (quality == "gray"), str(weapon))
	for type_id in amulets:
		for quality in LEVELS:
			var amulet := _item(2, type_id, quality)
			for unit_id in DemoEquipment.WEAPONS:
				_check(rules.can_equip(unit_id, "amulet", amulet), str([unit_id, amulet]))
			_check(not rules.can_equip("guardian", "weapon", amulet), "amulet in weapon")
			_check(rules.is_unique(type_id) == (type_id in BOSSES) and not amulet.is_relic, type_id)
			amulet.suffix = "test_stat"
			_check(not rules.valid_item(amulet), str(amulet))
	return true

func _invalid_items() -> bool:
	var item := _item(1, "sword", "orange", "test_stat")
	_check(rules.valid_item(item) and not item.is_relic, "ordinary legendary")
	for change in [
		{"quality": "unknown"}, {"type_id": "unknown"}, {"suffix": "test_bow"},
		{"suffix": ["test_stat", "test_special"]}, {"effect_level": 1}, {"uid": 1.5},
		{"is_unique": true}, {"is_relic": "false"}, {"quality": "green", "is_relic": true}
	]:
		_check(not rules.valid_item(item.merged(change, true)), str(change))
	_check(not rules.can_equip("unknown", "amulet", _item(2, BOSSES[0], "blue")), "unknown class")
	return true

func _round_trip() -> bool:
	var file_id := "avt38_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var game := root.get_node("GameState")
	var state := Services.run_state()
	var original: ArmySaveSystem = game.meta_save
	var save := DemoArmySave.new(file_id, rules)
	game.meta_save = save
	state.army_roster = ["guardian", "guardian", "archer"]
	state.normalize_army()
	var first: Dictionary = state.army_roster[0]
	var second: Dictionary = state.army_roster[1]
	var third: Dictionary = state.army_roster[2]
	var sword := _item(1, "sword", "orange", "test_stat")
	_check(rules.equip(first, sword), "first weapon")
	sword.uid = 2
	_check(rules.equip(second, sword), "independent copy")
	_check(not rules.equip(first, _item(3, "axe", "gray")), "occupied weapon")
	_check(not rules.equip(third, sword), "wrong class")
	_check(rules.equip(first, _item(3, BOSSES[0], "orange")), "first boss")
	_check(rules.equip(second, _item(4, BOSSES[1], "orange")), "second boss")
	_check(not rules.equip(second, _item(5, "test_amulet_0", "gray")), "occupied amulet")
	_check(rules.equip(third, _item(5, "dagger", "blue", "test_special")), "archer")
	state.backpack = [_item(6, "test_amulet_0", "orange", "", true)]
	state.next_item_uid = 7
	_check(not rules.equip(third, {"type_id": 1}), "malformed type")
	_check(not rules.valid_item(sword.merged({"suffix": "test_stat", "suffix_2": "test_special"})), "extra suffix")
	var expected: Array = state.army_roster.duplicate(true)
	_check(not rules.valid_item(_item(7, "axe", "gray", "test_stat")), "gray stat suffix")
	state.store_wave_snapshot()
	first.equipment.clear()
	state.retries_left = 1
	_check(state.retry_wave() and state.army_roster == expected, "wave retry")
	game.save_progress()
	game.meta_save = original
	var reader := DemoArmySave.new(file_id, rules)
	var loaded := reader.load_army()
	_check(loaded == expected, "owners and items after JSON")
	_check(reader.load_backpack() == state.backpack and reader.load_next_item_uid() == 7, "backpack")
	_check(not save.valid_roster(expected, [sword], 7), "duplicate UID")
	_check(not save.valid_roster(expected, [], 5), "reused next UID")
	var wrong_owner := expected.duplicate(true)
	wrong_owner[2].equipment.weapon = sword
	_check(not save.valid_roster(wrong_owner, [], 7), "incompatible owner")
	state.army_roster[2].equipment.armor = sword
	save.save_roster(state.army_roster, 1, [], 7, 0)
	_check(reader.load_army() == expected, "invalid save preserved previous roster")
	_check(DirAccess.remove_absolute(ProjectSettings.globalize_path(save.save_path)) == OK, "temporary file cleanup")
	return true

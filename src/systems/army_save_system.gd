class_name ArmySaveSystem
extends RefCounted

const SAVE_VERSION := 5
const DEFAULT_SAVE_PATH := "user://campaign_meta.json"
const LEGACY_SAVE_PATH := "user://meta_army.json"
const LEGACY_SAVE_FILE := "meta_army.json"

var save_path: String = DEFAULT_SAVE_PATH

func reset_progress() -> void:
	var data := _read_data()
	data["run_number"] = 1
	data["army"] = []
	data["backpack"] = []
	data["next_item_uid"] = maxi(1, int(data.get("next_item_uid", 1)))
	data["legendary_pity"] = 0
	_write_data(data)

func reset_meta() -> bool:
	var data := _read_data()
	data["treasury"] = 0
	data["upgrades"] = {}
	data["campaigns"] = 0
	data["wins"] = 0
	data["best_wave"] = 0
	data["total_deposited"] = 0
	data["run_number"] = 1
	data["army"] = []
	data["backpack"] = []
	data["legendary_pity"] = 0
	data["next_item_uid"] = maxi(1, int(data.get("next_item_uid", 1)))
	return _write_data(data)

func begin_run() -> int:
	var data := _read_data()
	var next_run := int(data.get("run_number", 0)) + 1
	data["run_number"] = next_run
	if not data.has("army"):
		data["army"] = []
	if not data.has("backpack"):
		data["backpack"] = []
	_write_data(data)
	return next_run

func load_army() -> Array:
	var data := _read_data()
	var army: Array = []
	for entry in data.get("army", []):
		if entry is String and BalanceData.get_data()["allies"].has(entry):
			army.append(entry)
		elif entry is Dictionary and BalanceData.get_data()["allies"].has(entry.get("id", "")):
			army.append({
				"id": entry["id"],
				"hp": maxf(0.01, float(entry.get("hp", 1.0))),
				"level": maxi(1, int(entry.get("level", 1))),
				"experience": maxf(0.0, float(entry.get("experience", 0.0))),
				"equipment": _valid_equipment(entry.get("equipment", {}), entry["id"])
			})
	return army

func load_backpack() -> Array:
	return _valid_items(_read_data().get("backpack", []))

func load_next_item_uid() -> int:
	return maxi(1, int(_read_data().get("next_item_uid", 1)))

func load_legendary_pity() -> int:
	return maxi(0, int(_read_data().get("legendary_pity", 0)))

func snapshot(units: Array) -> Array:
	var army: Array = []
	for unit in units:
		if unit is UnitInstance and unit.side == "ally" and unit.summon_kind.is_empty() and unit.is_alive():
			army.append({
				"id": unit.data.id,
				"hp": unit.hp,
				"level": unit.level,
				"experience": unit.experience,
				"equipment": unit.equipment.duplicate(true)
			})
	return army

func save_army(units: Array, run_number: int, backpack: Array, next_item_uid: int, legendary_pity: int) -> Array:
	var army := snapshot(units)
	save_roster(army, run_number, backpack, next_item_uid, legendary_pity)
	return army

func save_roster(army: Array, run_number: int, backpack: Array, next_item_uid: int, legendary_pity: int) -> void:
	var data := _read_data()
	data["run_number"] = maxi(1, run_number)
	data["army"] = army.duplicate(true)
	data["backpack"] = _valid_items(backpack)
	data["next_item_uid"] = maxi(1, next_item_uid)
	data["legendary_pity"] = maxi(0, legendary_pity)
	_write_data(data)

func reset_backpack() -> bool:
	var data := _read_data()
	data["backpack"] = []
	return _write_data(data)

func load_meta() -> Dictionary:
	var data := _read_data()
	var upgrades: Dictionary = {}
	var definitions: Dictionary = BalanceData.get_data().get("meta", {}).get("upgrades", {})
	var stored: Dictionary = data.get("upgrades", {})
	for upgrade_id in definitions:
		var definition: Dictionary = definitions[upgrade_id]
		var level := clampi(int(stored.get(upgrade_id, 0)), 0, int(definition.get("max_level", 0)))
		upgrades[upgrade_id] = level
	return {
		"treasury": maxi(0, int(data.get("treasury", 0))),
		"upgrades": upgrades,
		"campaigns": maxi(0, int(data.get("campaigns", 0))),
		"wins": maxi(0, int(data.get("wins", 0))),
		"best_wave": maxi(0, int(data.get("best_wave", 0))),
		"total_deposited": maxi(0, int(data.get("total_deposited", 0)))
	}

func load_treasury() -> int:
	return int(load_meta()["treasury"])

func load_upgrades() -> Dictionary:
	return load_meta()["upgrades"]

func upgrade_level(upgrade_id: String) -> int:
	return int(load_upgrades().get(upgrade_id, 0))

func upgrade_cost(upgrade_id: String) -> int:
	var definition := BalanceData.meta_upgrade(upgrade_id)
	var costs: Array = definition.get("costs", [])
	var level := upgrade_level(upgrade_id)
	return int(costs[level]) if level >= 0 and level < costs.size() else -1

func buy_upgrade(upgrade_id: String) -> Dictionary:
	var definition := BalanceData.meta_upgrade(upgrade_id)
	if definition.is_empty():
		return {"success": false, "message": "Улучшение не найдено"}
	var level := upgrade_level(upgrade_id)
	var max_level := int(definition.get("max_level", 0))
	if level >= max_level:
		return {"success": false, "message": "Улучшение уже максимального уровня"}
	var cost := upgrade_cost(upgrade_id)
	if cost < 0:
		return {"success": false, "message": "Не задана стоимость следующего уровня"}
	var data := _read_data()
	var treasury := maxi(0, int(data.get("treasury", 0)))
	if treasury < cost:
		return {"success": false, "message": "В казне недостаточно золота: нужно %d" % cost}
	data["treasury"] = treasury - cost
	var upgrades: Dictionary = data.get("upgrades", {})
	upgrades[upgrade_id] = level + 1
	data["upgrades"] = upgrades
	_write_data(data)
	return {
		"success": true,
		"message": "%s улучшено до уровня %d" % [str(definition.get("name", upgrade_id)), level + 1],
		"level": level + 1,
		"cost": cost
	}

func deposit_to_treasury(amount: int, won: bool, wave: int) -> Dictionary:
	var data := _read_data()
	var gain := maxi(0, amount)
	data["treasury"] = maxi(0, int(data.get("treasury", 0)) + gain)
	data["total_deposited"] = maxi(0, int(data.get("total_deposited", 0)) + gain)
	data["campaigns"] = maxi(0, int(data.get("campaigns", 0)) + 1)
	data["wins"] = maxi(0, int(data.get("wins", 0)) + (1 if won else 0))
	data["best_wave"] = maxi(int(data.get("best_wave", 0)), maxi(0, wave))
	_write_data(data)
	return {
		"treasury": int(data["treasury"]),
		"total_deposited": int(data["total_deposited"]),
		"campaigns": int(data["campaigns"]),
		"wins": int(data["wins"]),
		"best_wave": int(data["best_wave"])
	}

func _read_data() -> Dictionary:
	var path := save_path
	var migrate := false
	if not FileAccess.file_exists(path) and save_path == DEFAULT_SAVE_PATH:
		if FileAccess.file_exists(LEGACY_SAVE_PATH):
			path = LEGACY_SAVE_PATH
			migrate = true
		else:
			var user_data_parent := OS.get_user_data_dir().get_base_dir()
			if DirAccess.dir_exists_absolute(user_data_parent):
				for dir_name in DirAccess.get_directories_at(user_data_parent):
					var legacy_abs := user_data_parent.path_join(dir_name).path_join(LEGACY_SAVE_FILE)
					if FileAccess.file_exists(legacy_abs):
						path = legacy_abs
						migrate = true
						break
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		return {}
	var data: Dictionary = parsed
	if migrate:
		_migrate_legacy_data(data)
	return data

func _migrate_legacy_data(data: Dictionary) -> void:
	if data.has("bank") and not data.has("treasury"):
		data["treasury"] = data["bank"]
	data.erase("bank")
	if data.has("total_banked") and not data.has("total_deposited"):
		data["total_deposited"] = data["total_banked"]
	data.erase("total_banked")
	var upgrades: Variant = data.get("upgrades", {})
	if upgrades is Dictionary:
		for legacy_id in ["extra_spin", "reroll"]:
			if upgrades.has(legacy_id):
				var new_id: String = "extra_muster" if legacy_id == "extra_spin" else "column_redraw"
				if not upgrades.has(new_id):
					upgrades[new_id] = upgrades[legacy_id]
				upgrades.erase(legacy_id)
		data["upgrades"] = upgrades

func _write_data(data: Dictionary) -> bool:
	data["version"] = SAVE_VERSION
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_warning("Не удалось сохранить армию и рюкзак: " + save_path)
		return false
	file.store_string(JSON.stringify(data))
	return true

func _valid_equipment(source: Variant, _unit_id: String) -> Dictionary:
	var result: Dictionary = {}
	if not source is Dictionary:
		return result
	for slot_id in source:
		var item: Variant = source[slot_id]
		if item is Dictionary and _is_valid_item(item):
			result[slot_id] = item.duplicate(true)
	return result

func _valid_items(source: Variant) -> Array:
	var result: Array = []
	if not source is Array:
		return result
	for item in source:
		if item is Dictionary and _is_valid_item(item):
			result.append(item.duplicate(true))
	return result

func _is_valid_item(data: Dictionary) -> bool:
	var loot: Dictionary = BalanceData.get_data()["loot"]
	return loot["item_types"].has(data.get("type_id", "")) and loot["rarities"].has(data.get("quality", ""))

class_name ArmySaveSystem
extends RefCounted

const SAVE_VERSION := 4

var save_path: String = "user://meta_army.json"

func reset_progress() -> void:
	var previous := _read_data()
	var backpack: Array = _valid_items(previous.get("backpack", [])).filter(func(item: Dictionary) -> bool: return str(item.get("quality", "")) == "orange")
	var seen: Dictionary = {}
	for item in backpack:
		seen[int(item.get("uid", 0))] = true
	for unit in previous.get("army", []):
		if not unit is Dictionary:
			continue
		for slot_id in unit.get("equipment", {}):
			var item: Variant = unit["equipment"][slot_id]
			if item is Dictionary and str(item.get("quality", "")) == "orange" and not seen.has(int(item.get("uid", 0))):
				backpack.append(item.duplicate(true))
				seen[int(item.get("uid", 0))] = true
	_write_data({
		"run_number": 1,
		"army": [],
		"backpack": backpack,
		"next_item_uid": maxi(1, int(previous.get("next_item_uid", 1))),
		"legendary_pity": maxi(0, int(previous.get("legendary_pity", 0)))
	})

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
				"equipment": _valid_equipment(entry.get("equipment", {}))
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
		if unit is UnitInstance and unit.side == "ally" and unit.is_alive():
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
	_write_data({
		"run_number": maxi(1, run_number),
		"army": army.duplicate(true),
		"backpack": _valid_items(backpack),
		"next_item_uid": maxi(1, next_item_uid),
		"legendary_pity": maxi(0, legendary_pity)
	})

func _read_data() -> Dictionary:
	if not FileAccess.file_exists(save_path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	return parsed if parsed is Dictionary else {}

func _write_data(data: Dictionary) -> bool:
	data["version"] = SAVE_VERSION
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_warning("Не удалось сохранить армию и рюкзак: " + save_path)
		return false
	file.store_string(JSON.stringify(data))
	return true

func _valid_equipment(source: Variant) -> Dictionary:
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

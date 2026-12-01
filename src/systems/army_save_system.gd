class_name ArmySaveSystem
extends RefCounted

var save_path: String = "user://meta_army.json"

func reset_progress() -> void:
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_warning("Не удалось сбросить новую игру: " + save_path)
	else:
		file.store_string(JSON.stringify({"version": 3, "run_number": 1, "army": []}))

func begin_run() -> int:
	var data: Dictionary = {}
	if FileAccess.file_exists(save_path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
		if parsed is Dictionary:
			data = parsed
	var next_run := int(data.get("run_number", 0)) + 1
	data["version"] = 3
	data["run_number"] = next_run
	if not data.has("army"):
		data["army"] = []
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_warning("Не удалось сохранить номер забега: " + save_path)
	else:
		file.store_string(JSON.stringify(data))
	return next_run

func load_army() -> Array:
	if not FileAccess.file_exists(save_path):
		return []
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not parsed is Dictionary or not parsed.get("army", null) is Array:
		return []
	var army: Array = []
	for entry in parsed["army"]:
		if entry is String and BalanceData.get_data()["allies"].has(entry):
			army.append(entry)
		elif entry is Dictionary and BalanceData.get_data()["allies"].has(entry.get("id", "")):
			army.append({
				"id": entry["id"],
				"hp": maxf(0.01, float(entry.get("hp", 1.0))),
				"level": maxi(1, int(entry.get("level", 1))),
				"experience": maxf(0.0, float(entry.get("experience", 0.0)))
			})
	return army

func snapshot(units: Array) -> Array:
	var army: Array = []
	for unit in units:
		if unit is UnitInstance and unit.side == "ally" and unit.is_alive():
			army.append({
				"id": unit.data.id,
				"hp": unit.hp,
				"level": unit.level,
				"experience": unit.experience
			})
	return army

func save_army(units: Array, run_number: int = 1) -> Array:
	var army := snapshot(units)
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_warning("Не удалось сохранить армию: " + save_path)
		return []
	file.store_string(JSON.stringify({"version": 3, "run_number": maxi(1, run_number), "army": army}))
	return army

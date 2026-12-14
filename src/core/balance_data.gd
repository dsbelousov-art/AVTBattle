class_name BalanceData
extends RefCounted

static var _cache: Dictionary = {}
static var _defaults: Dictionary = {}
static var save_path: String = "res://data/balance.json"

static func get_data() -> Dictionary:
	if _cache.is_empty():
		var text := FileAccess.get_file_as_string("res://data/balance.json")
		var parsed: Variant = JSON.parse_string(text)
		assert(parsed is Dictionary, "balance.json must contain a valid object")
		_cache = parsed
		_defaults = parsed.duplicate(true)
	return _cache

static func read_value(path: Array) -> Variant:
	var current: Variant = get_data()
	for key in path:
		current = current[key]
	return current

static func write_value(path: Array, value: Variant) -> void:
	assert(not path.is_empty())
	var current: Variant = get_data()
	for index in range(path.size() - 1):
		current = current[path[index]]
	current[path[path.size() - 1]] = value

static func reset_to_defaults() -> void:
	get_data()
	_cache = _defaults.duplicate(true)

static func save_to_disk() -> bool:
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(get_data(), "\t"))
	file.close()
	_defaults = get_data().duplicate(true)
	return true

static func save_units_csv(path: String = "res://data/units.csv") -> bool:
	var keys: Dictionary = {}
	for section in ["allies", "enemies"]:
		for unit in get_data()[section].values():
			for key in unit:
				keys[key] = true
	var columns: Array = keys.keys()
	columns.sort()
	var rows: Array = ["side,id," + ",".join(columns)]
	for section in ["allies", "enemies"]:
		var side := "ally" if section == "allies" else "enemy"
		for unit_id in get_data()[section]:
			var unit: Dictionary = get_data()[section][unit_id]
			var cells: Array = [_csv_cell(side), _csv_cell(unit_id)]
			for key in columns:
				cells.append(_csv_cell(unit.get(key, "")))
			rows.append(",".join(cells))
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string("\uFEFF" + "\n".join(rows) + "\n")
	file.close()
	return true

static func _csv_cell(value: Variant) -> String:
	var text := str(value).replace("\"", "\"\"")
	return "\"%s\"" % text

static func reload() -> void:
	_cache.clear()

static func symbol_data(symbol_id: String) -> Dictionary:
	return get_data()["symbols"][symbol_id]

static func ally_data(unit_id: String) -> Dictionary:
	return get_data()["allies"][unit_id]

static func enemy_data(unit_id: String) -> Dictionary:
	return get_data()["enemies"][unit_id]

static func wave_data(wave: int) -> Dictionary:
	return get_data()["waves"][wave - 1]

static func wave_reward(wave: int) -> int:
	return roundi(float(wave_data(wave)["reward"]) * float(get_data()["run"]["reward_multiplier"]))

static func campaign_waves() -> int:
	var campaign: Dictionary = get_data().get("campaign", {})
	var configured := int(campaign.get("waves", get_data()["waves"].size()))
	return clampi(configured, 1, get_data()["waves"].size())

static func is_final_wave(wave: int) -> bool:
	return wave >= campaign_waves()

static func is_boss_wave(wave: int) -> bool:
	var campaign: Dictionary = get_data().get("campaign", {})
	for boss_wave in campaign.get("boss_waves", []):
		if int(boss_wave) == int(wave):
			return true
	return false

static func boss_id_for_wave(wave: int, run_number: int = 1) -> String:
	var variants: Array = get_data().get("boss_variants", {}).get(str(wave), [])
	if variants.is_empty():
		return ""
	return str(variants[clampi(run_number - 1, 0, variants.size() - 1)])

static func meta_upgrade(upgrade_id: String) -> Dictionary:
	return get_data().get("meta", {}).get("upgrades", {}).get(upgrade_id, {})

static func wave_snapshot(wave: int) -> Dictionary:
	var info := wave_data(wave)
	return {"enemies": info["enemies"].duplicate(true), "comment": str(info.get("comment", ""))}

static func wave_history(wave: int) -> Array:
	var history: Dictionary = get_data().get("wave_history", {})
	return history.get(str(wave), []).duplicate(true)

static func save_wave_configuration(wave: int, enemies: Dictionary, comment: String, previous: Dictionary = {}) -> bool:
	if not previous.is_empty():
		var history := _editable_wave_history(wave)
		history.push_front({
			"enemies": previous.get("enemies", {}).duplicate(true),
			"comment": str(previous.get("comment", "")),
			"saved_at": Time.get_datetime_string_from_system(false, true)
		})
		while history.size() > 5:
			history.pop_back()
	var normalized: Dictionary = {}
	for unit_id in enemies:
		var count := maxi(0, int(enemies[unit_id]))
		if count > 0:
			normalized[unit_id] = count
	wave_data(wave)["enemies"] = normalized
	wave_data(wave)["comment"] = comment
	return save_to_disk()

static func restore_wave_configuration(wave: int, index: int) -> bool:
	var history := _editable_wave_history(wave)
	if index < 0 or index >= history.size():
		return false
	var selected: Dictionary = history[index].duplicate(true)
	var current := wave_snapshot(wave)
	current["saved_at"] = Time.get_datetime_string_from_system(false, true)
	history.remove_at(index)
	history.push_front(current)
	while history.size() > 5:
		history.pop_back()
	wave_data(wave)["enemies"] = selected.get("enemies", {}).duplicate(true)
	wave_data(wave)["comment"] = str(selected.get("comment", ""))
	return save_to_disk()

static func _editable_wave_history(wave: int) -> Array:
	var data := get_data()
	if not data.has("wave_history"):
		data["wave_history"] = {}
	if not data["wave_history"].has(str(wave)):
		data["wave_history"][str(wave)] = []
	return data["wave_history"][str(wave)]

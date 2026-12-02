class_name BalanceData
extends RefCounted

static var _cache: Dictionary = {}
static var _defaults: Dictionary = {}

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
	var file := FileAccess.open("res://data/balance.json", FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(get_data(), "\t"))
	_defaults = get_data().duplicate(true)
	return true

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

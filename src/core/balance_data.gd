class_name BalanceData
extends RefCounted

static var _cache: Dictionary = {}

static func get_data() -> Dictionary:
	if _cache.is_empty():
		var text := FileAccess.get_file_as_string("res://data/balance.json")
		var parsed: Variant = JSON.parse_string(text)
		assert(parsed is Dictionary, "balance.json must contain a valid object")
		_cache = parsed
	return _cache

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

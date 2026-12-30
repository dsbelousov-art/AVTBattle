class_name ChaosEvents
extends RefCounted

const Core = preload("res://src/systems/chaos_core.gd")
const CATEGORIES = ["positive", "negative", "unpredictable"]

const EFFECTS = {
	"fixture_positive": "positive",
	"fixture_negative": "negative",
	"fixture_unpredictable": "unpredictable",
	"fixture_mutants": "unpredictable",
}
const FIELDS = ["id", "phase", "scale", "category", "effect", "requires", "excludes"]

var core: Core
var fixture_score := 0
var _catalog := []
var _roll: Callable
var _last_action := -1
var _pending := []
var _draws: Array[float] = []
var _cursor := 0

func _init(meter: Core, catalog: Array, roll: Callable) -> void:
	core = meter
	_roll = roll
	repair_catalog(catalog)

func repair_catalog(catalog: Array) -> bool:
	if catalog.is_empty() or not _valid_catalog(catalog):
		return false
	_catalog = catalog.duplicate(true)
	return true

func _valid_flags(flags: Variant) -> bool:
	if flags is not Array:
		return false
	for flag in flags:
		if flag is not String or flag.is_empty() or flag.strip_edges() != flag:
			return false
	return true

func _valid_catalog(catalog: Array) -> bool:
	var ids := {}
	for entry in catalog:
		if entry is not Dictionary or not entry.has_all(["id", "phase", "scale", "category", "effect"]):
			return false
		for field in entry:
			if field not in FIELDS:
				return false
		if entry.id is not String or entry.id.is_empty() or entry.id.strip_edges() != entry.id or ids.has(entry.id):
			return false
		ids[entry.id] = true
		if entry.phase is not int or entry.phase not in Core.Phase.values():
			return false
		if entry.scale is not int or entry.scale < 1 or entry.scale > 6:
			return false
		if entry.category not in CATEGORIES or not EFFECTS.has(entry.effect) or EFFECTS[entry.effect] != entry.category:
			return false
		var required: Variant = entry.get("requires", [])
		var excluded: Variant = entry.get("excludes", [])
		if not _valid_flags(required) or not _valid_flags(excluded):
			return false
		if required.any(func(flag): return flag in excluded):
			return false
	return true

# A missing candidate must not let a retry change the chance, scale or category.
func _draw() -> float:
	if _cursor == _draws.size():
		_draws.append(_roll.call())
	_cursor += 1
	return _draws[_cursor - 1]

func _pick(weights: Array) -> int:
	var draw := _draw()
	var total := 0.0
	for index in weights.size():
		total += weights[index]
		if draw < total / 100.0:
			return index
	return -1

func _scale(_value: int) -> int:
	return _pick(core.rules.scale_percent[core.rune() - 1]) + 1

func _candidates(scale: int, category: String, action: Dictionary, flags: Array) -> Array:
	var pools := {"positive": [], "negative": [], "unpredictable": []}
	for entry in _catalog:
		if entry.phase != core.phase or entry.scale != scale:
			continue
		if entry.get("requires", []).any(func(flag): return flag not in flags):
			continue
		if entry.get("excludes", []).any(func(flag): return flag in flags):
			continue
		if entry.effect == "fixture_mutants" and action.get("summon") != 3:
			continue
		pools[entry.category].append(entry)
	if scale == 6:
		for candidates in pools.values():
			if candidates.is_empty():
				return []
	return pools[category]

func _effect(entry: Dictionary, flags: Array) -> Dictionary:
	match entry.effect:
		"fixture_positive":
			return {"fixture_score": 1}
		"fixture_negative":
			return {"fixture_score": -1}
		"fixture_unpredictable":
			return {"fixture_score": 1 if "advantage" in flags else -1}
		"fixture_mutants":
			return {"mutants": 3}
	return {}

func _prepare(scale: int, action: Dictionary, weights: Array, flags: Array) -> Dictionary:
	var index := _pick(weights)
	if index < 0:
		return {}
	var category: String = CATEGORIES[index]
	var pool := _candidates(scale, category, action, flags)
	if pool.is_empty():
		return {}
	var pick := 0 if pool.size() == 1 else int(_draw() * pool.size())
	if pick < 0 or pick >= pool.size():
		return {}
	var entry: Dictionary = pool[pick]
	var effect := _effect(entry, flags)
	if effect.is_empty():
		return {}
	return {"id": entry.id, "category": category, "effect": effect}

func resolve(action_id: int, action: Dictionary, bonus: int = 0, seconds: float = 0.0,
		favor: String = "base", flags: Array = []) -> Dictionary:
	if action_id <= _last_action or _catalog.is_empty() or not _valid_flags(flags):
		return {}
	if favor not in ["base", "maximum"]:
		return {}
	var request := [action_id, action, bonus, seconds, favor, core.phase, core.value]
	if not _pending.is_empty() and _pending != request:
		return {}
	_cursor = 0
	var weights: Array = core.rules.category_percent[favor]
	var result := core.resolve(action, _draw, _scale, bonus, seconds, _prepare.bind(action, weights, flags))
	if result.is_empty():
		if not _draws.is_empty():
			_pending = request.duplicate(true)
		return {}
	_pending.clear()
	_draws.clear()
	if result.has("event"):
		fixture_score += result.event.effect.get("fixture_score", 0)
	_last_action = action_id
	result.action_id = action_id
	result.phase = core.phase
	result.after = core.value
	return result

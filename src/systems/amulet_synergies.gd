extends RefCounted

const QUALITIES := ["gray", "green", "blue", "purple", "orange"]

var _profiles: Dictionary
var _rules: Dictionary
var _discoveries: Dictionary
var _on_discovered: Callable
var _active_secrets: Dictionary = {}


func _init(profiles: Dictionary, rules: Dictionary, known: Dictionary, on_discovered: Callable) -> void:
	_profiles = profiles
	_rules = rules
	_discoveries = known.duplicate()
	_on_discovered = on_discovered


func preview(army: Array) -> Dictionary:
	var effects := _resolve(army)
	for id in effects.keys():
		if _rules[id].get("secret", false) and not _discoveries.has(id):
			effects.erase(id)
	return effects


func recalculate_battle(army: Array) -> Dictionary:
	var effects := _resolve(army)
	_active_secrets.clear()
	for id in effects:
		if _rules[id].get("secret", false):
			_active_secrets[id] = true
	return effects


# The combat adapter confirms application, including the first tick of a passive.
func confirm_activation(id: String) -> bool:
	if not _active_secrets.has(id) or _discoveries.has(id):
		return false
	_discoveries[id] = true
	_on_discovered.call(id)
	return true


func _resolve(army: Array) -> Dictionary:
	var effects := {}
	var equipped := {}
	var living := {}
	for unit in army:
		var item: Dictionary = unit.amulet
		if item.is_empty() or not _profiles.has(item.type_id) or item.quality not in QUALITIES:
			continue
		_register_member(equipped, item.type_id, unit.id)
		if unit.alive:
			_register_member(living, item.type_id, unit.id)
		var values := _values(item)
		for id in values:
			var rule: Dictionary = _rules[id]
			if not unit.alive and not rule.get("persist_on_death", false):
				continue
			if rule.has("condition") and not rule.condition.call(unit, army):
				continue
			_add(effects, id, unit.id, values[id])

	for id in _rules:
		var rule: Dictionary = _rules[id]
		if rule.kind != "set" or rule.requires.is_empty():
			continue
		var members := equipped if rule.get("persist_on_death", false) else living
		if not members.has_all(rule.requires):
			continue
		var sources := []
		for type_id in rule.requires:
			sources.append_array(members[type_id])
		effects[id] = {"value": rule.value, "sources": sources}
	return effects


func _register_member(members: Dictionary, type_id: String, owner: int) -> void:
	if not members.has(type_id):
		members[type_id] = []
	members[type_id].append(owner)


# Numeric upgrades replace an existing value. Only mechanical tiers introduce IDs.
func _values(item: Dictionary) -> Dictionary:
	var values := {}
	var profile: Dictionary = _profiles[item.type_id]
	for quality in QUALITIES:
		var layer: Dictionary = profile.get(quality, {})
		var numeric: bool = quality in ["green", "purple"]
		for id in layer:
			if values.has(id) == numeric:
				values[id] = layer[id]
		if quality == item.quality:
			break
	return values


func _add(effects: Dictionary, id: String, owner: int, value: float) -> void:
	var rule: Dictionary = _rules[id]
	match rule.kind:
		"personal":
			if not effects.has(id):
				effects[id] = {}
			effects[id][owner] = value
		"army":
			if not effects.has(id):
				effects[id] = {"value": value, "source": owner, "suppressed": []}
			elif value > effects[id].value:
				effects[id].suppressed.append(effects[id].source)
				effects[id].source = owner
				effects[id].value = value
			else:
				effects[id].suppressed.append(owner)
		"stack":
			if not effects.has(id):
				effects[id] = {"value": 0.0, "sources": []}
			var stack: Dictionary = effects[id]
			stack.sources.append(owner)
			stack.value = minf(rule.cap, stack.value + value)

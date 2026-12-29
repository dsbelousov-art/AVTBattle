extends RefCounted

# Правила слота предоставляет AVT-38 (can_equip, effect_level).
# Профиль оружия содержит innate, suffixes по ID и levels по номеру I–III.
# Каждый модификатор задаёт прибавки stats и/или список effects.
var _equipment: RefCounted
var _profiles: Dictionary

func _init(equipment: RefCounted, profiles: Dictionary) -> void:
	_equipment = equipment
	_profiles = profiles.duplicate(true)

# Пересчитываем решение из исходных параметров, даже если изменились только цель
# или укрытие. Пустой результат означает, что предмет или профиль отклонён.
func resolve(fighter: Dictionary, context: Dictionary) -> Dictionary:
	var decision := {
		"stats": fighter.stats.duplicate(true),
		"mode": fighter.mode,
		"action": fighter.action,
		"effects": [],
		"leave_cover": false,
		"control": ""
	}
	var slots: Dictionary = fighter.get("equipment", {})
	if not slots.has("weapon"):
		return decision
	var item: Dictionary = slots.weapon
	if not _equipment.can_equip(fighter.id, "weapon", item):
		return {}
	var profile: Dictionary = _profiles.get(item.type_id, {})
	var level: int = _equipment.effect_level(item)
	if not profile.has("innate"):
		return {}
	_apply(decision, profile.innate)
	if not item.suffix.is_empty():
		var suffixes: Dictionary = profile.get("suffixes", {})
		if not suffixes.has(item.suffix):
			return {}
		_apply(decision, suffixes[item.suffix])
	if level > 0:
		var levels: Dictionary = profile.get("levels", {})
		if not levels.has(level):
			return {}
		_apply(decision, levels[level])

	match item.type_id:
		"dagger":
			decision.mode = "melee"
		"fire_staff", "ice_staff":
			decision.action = "attack"
		"heavy_bow":
			decision.leave_cover = context.get("in_cover", false) and context.get("far_target", false)
		"axe":
			if context.get("armored", false) or context.get("heavy", false) or context.get("is_boss", false):
				if not profile.has("vs_armor"):
					return {}
				_apply(decision, profile.vs_armor)
		"lasso":
			decision.control = "slow" if context.get("is_boss", false) else "pull"
	return decision

func _apply(decision: Dictionary, modifier: Dictionary) -> void:
	var stats: Dictionary = modifier.get("stats", {})
	for key in stats:
		decision.stats[key] = decision.stats.get(key, 0) + stats[key]
	decision.effects.append_array(modifier.get("effects", []).duplicate(true))

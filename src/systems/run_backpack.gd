extends RefCounted

# Стопки — представление рюкзака. Каждый экземпляр сохраняет собственный uid.
# Ключ равенства и порядок задаёт вызывающий код, без зависимости от каталога.
static func stacks(backpack: Array, identity: Callable, sort_key: Callable) -> Array:
	var groups := {}
	for item in backpack:
		var key: Variant = identity.call(item)
		if not groups.has(key):
			groups[key] = []
		groups[key].append(item)
	var result := groups.values()
	result.sort_custom(func(left: Array, right: Array) -> bool:
		var a: Variant = sort_key.call(left[0])
		var b: Variant = sort_key.call(right[0])
		if a == b:
			return left[0]["uid"] < right[0]["uid"]
		return a < b
	)
	return result

static func _index(backpack: Array, uid: int) -> int:
	for index in range(backpack.size()):
		if backpack[index]["uid"] == uid:
			return index
	return -1

static func take(backpack: Array, uid: int) -> Dictionary:
	var index := _index(backpack, uid)
	return backpack.pop_at(index) if index >= 0 else {}

# Возвращает выручку для зачисления вызывающим кодом. Ноль означает отказ.
static func sell(backpack: Array, roster: Array, uid: int, prices: Dictionary) -> int:
	var index := _index(backpack, uid)
	if index < 0:
		return 0
	for unit in roster:
		if unit is Dictionary:
			for equipped in unit.get("equipment", {}).values():
				if equipped is Dictionary and equipped["uid"] == uid:
					return 0
	var price: int = prices.get(backpack[index]["quality"], 0)
	if price <= 0:
		return 0
	backpack.remove_at(index)
	return price

# Вызывать после всех воскрешений, до построения списка выживших.
static func recover_after_victory(backpack: Array, allies: Array) -> Array:
	var recovered := []
	var owned := {}
	for item in backpack:
		owned[item["uid"]] = true
	for unit: UnitInstance in allies:
		if unit.side != "ally" or not unit.summon_kind.is_empty() or unit.is_alive():
			continue
		for item in unit.equipment.values():
			if item is Dictionary and not owned.has(item["uid"]):
				owned[item["uid"]] = true
				recovered.append(item)
		unit.equipment.clear()
	backpack.append_array(recovered)
	return recovered

# Только добыча текущего похода. Вызывается после отказа от повтора.
static func discard_run_loot(state: Node) -> void:
	state.backpack.clear()
	for unit in state.army_roster + state.final_army:
		if unit is Dictionary and unit.has("equipment"):
			unit["equipment"].clear()
	state.pending_loot.clear()
	state.loot_report.clear()
	state.wave_snapshot.clear()

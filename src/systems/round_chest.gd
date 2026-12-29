extends RefCounted

const RARITIES := ["gray", "green", "blue", "purple", "orange"]
const BOSS_MINIMUM := {5: "blue", 10: "purple"}

var _offer: Dictionary = {}
var _confirmed := false


# One instance per victory. The caller supplies the current wave's test data.
func open(wave: int, difficulty: int, classes: Array, catalog: Array, table: Dictionary,
		rng: RandomNumberGenerator, extra_options: int = 0) -> Dictionary:
	if not _offer.is_empty():
		return _offer.duplicate(true)
	if wave < 1 or wave > 15 or difficulty < 0 or difficulty > 2 or extra_options < 0:
		return {"error": "invalid_round"}
	if wave == 15:
		_offer = {"contract": "AVT-34", "reward": "legendary_relic"}
		return _offer.duplicate(true)

	var weights: Dictionary = table.get("weights", {})
	var total := _total_weight(weights)
	var minimum := RARITIES.find(table.get("minimum", BOSS_MINIMUM.get(wave, "")))
	if minimum < 0 or total == 0:
		return {"error": "invalid_table"}
	if BOSS_MINIMUM.has(wave):
		minimum = maxi(minimum, RARITIES.find(BOSS_MINIMUM[wave]))

	var rolls: Array = []
	var best := minimum
	for i in range(difficulty + 1):
		var rank := _roll(weights, rng.randi_range(1, total))
		rolls.append(RARITIES[rank])
		best = maxi(best, rank)

	var boss := BOSS_MINIMUM.has(wave)
	var size := 5 if boss else 3
	var options := _draw_options(catalog, classes, wave, RARITIES[best], size + extra_options, rng)
	if options.is_empty():
		return {"error": "insufficient_catalog"}
	_offer = {
		"rolls": rolls,
		"rarity": RARITIES[best],
		"options": options,
		"take": 2 if boss else 1,
	}
	return _offer.duplicate(true)


func confirm(indices: Array) -> Dictionary:
	if _confirmed:
		return {"error": "already_confirmed"}
	if not _offer.has("options") or indices.size() != _offer.take:
		return {"error": "invalid_selection"}
	var selected := []
	var options: Array = _offer.options
	for index in indices:
		if typeof(index) != TYPE_INT or index < 0 or index >= options.size():
			return {"error": "invalid_selection"}
		if options[index] in selected:
			return {"error": "invalid_selection"}
		selected.append(options[index])
	_confirmed = true
	return {"items": selected.duplicate(true)}


func _total_weight(weights: Dictionary) -> int:
	var total := 0
	for rarity in weights:
		var weight: Variant = weights[rarity]
		if rarity not in RARITIES or typeof(weight) != TYPE_INT or weight < 0 or weight > 2147483647 - total:
			return 0
		total += weight
	return total


func _roll(weights: Dictionary, ticket: int) -> int:
	for rank in range(RARITIES.size()):
		ticket -= int(weights.get(RARITIES[rank], 0))
		if ticket <= 0:
			return rank
	return -1


func _draw_options(catalog: Array, classes: Array, wave: int, rarity: String, count: int,
		rng: RandomNumberGenerator) -> Array:
	var pool := []
	var weapons := []
	var amulets := []
	for item in catalog:
		if item.rarity != rarity or item in pool:
			continue
		match item.kind:
			"amulet":
				var boss_wave: int = item.get("boss_wave", 0)
				if boss_wave != 0 and (boss_wave != wave or not BOSS_MINIMUM.has(wave)):
					continue
				if boss_wave != 0 or not BOSS_MINIMUM.has(wave):
					amulets.append(item)
			"weapon":
				if item.class_id not in classes:
					continue
				weapons.append(item)
			_:
				continue
		pool.append(item)

	if weapons.is_empty() or amulets.is_empty() or pool.size() < count:
		return []
	var options := [weapons[rng.randi_range(0, weapons.size() - 1)],
			amulets[rng.randi_range(0, amulets.size() - 1)]]
	for item in options:
		pool.erase(item)
	while options.size() < count:
		options.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	return options

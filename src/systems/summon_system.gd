class_name SummonSystem
extends RefCounted

func resolve(result: SpinResult, lines_override: Variant = null) -> Dictionary:
	var summoned: Array = []
	var gold: int = 0
	var bonus: float = 0.0
	var line_units: Dictionary = {}
	var lines: Array = result.winning_lines if lines_override == null else lines_override
	for line in lines:
		match line["effect"]:
			"unit":
				summoned.append(line["symbol"])
				line_units[line["line"]] = line["symbol"]
			"gold":
				gold += int(line["amount"])
			"charge":
				bonus += float(line["amount"])
		if line["effect"] in ["gold", "charge"]:
			var available: Array = BalanceData.get_data()["allies"].keys().filter(func(unit_id: String) -> bool: return bool(BalanceData.ally_data(unit_id).get("summonable", true)))
			var fighter: String = Services.rng().pick(available)
			summoned.append(fighter)
			line_units[line["line"]] = fighter
	return {"units": summoned, "gold": gold, "damage_bonus": bonus, "line_units": line_units}

func create_allies(unit_ids: Array, existing: Array = []) -> Array:
	var allies: Array = []
	for descriptor in unit_ids:
		var unit_id: String = descriptor if descriptor is String else descriptor["id"]
		var unit := UnitInstance.new(UnitData.new(unit_id, "ally"), Vector2.ZERO)
		if descriptor is Dictionary:
			unit.equipment = descriptor.get("equipment", {}).duplicate(true)
			unit.set_progress(int(descriptor.get("level", 1)), float(descriptor.get("experience", 0.0)), float(descriptor.get("hp", unit.data.max_hp)))
		allies.append(unit)
	if existing.is_empty():
		FormationSystem.new().apply_allies(allies)
	else:
		FormationSystem.new().place_new_allies(existing, allies)
	return allies

class_name SummonSystem
extends RefCounted

## Длинная лента режет частоту линий; линия юнитов компенсирует это двумя бойцами.
const UNIT_SUMMONS_PER_LINE := 2

func resolve(result: SpinResult, lines_override: Variant = null) -> Dictionary:
	var summoned: Array = []
	var gold: int = 0
	var bonus: float = 0.0
	var line_units: Dictionary = {}
	var line_counts: Dictionary = {}
	var lines: Array = result.winning_lines if lines_override == null else lines_override
	for line in lines:
		match line["effect"]:
			"unit":
				for _index in range(UNIT_SUMMONS_PER_LINE):
					summoned.append(line["symbol"])
				line_units[line["line"]] = line["symbol"]
				line_counts[line["line"]] = UNIT_SUMMONS_PER_LINE
			"gold":
				gold += int(line["amount"])
			"charge":
				bonus += float(line["amount"])
		if line["effect"] in ["gold", "charge"]:
			var fighter := str(BalanceData.symbol_data(str(line["symbol"])).get("summon", ""))
			if fighter.is_empty():
				var available: Array = BalanceData.get_data()["allies"].keys().filter(func(unit_id: String) -> bool: return bool(BalanceData.ally_data(unit_id).get("summonable", true)))
				fighter = Services.rng().pick(available)
			summoned.append(fighter)
			line_units[line["line"]] = fighter
			line_counts[line["line"]] = 1
	return {"units": summoned, "gold": gold, "damage_bonus": bonus, "line_units": line_units, "line_counts": line_counts}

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

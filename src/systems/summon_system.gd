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
			var fighter: String = Services.rng().pick(BalanceData.get_data()["allies"].keys())
			summoned.append(fighter)
			line_units[line["line"]] = fighter
	return {"units": summoned, "gold": gold, "damage_bonus": bonus, "line_units": line_units}

func create_allies(unit_ids: Array, existing: Array = []) -> Array:
	var allies: Array = []
	var role_counts := {"guardian": 0, "archer": 0, "healer": 0}
	for existing_unit in existing:
		role_counts[existing_unit.data.id] = int(role_counts.get(existing_unit.data.id, 0)) + 1
	for descriptor in unit_ids:
		var unit_id: String = descriptor if descriptor is String else descriptor["id"]
		var index: int = role_counts.get(unit_id, 0)
		role_counts[unit_id] = index + 1
		var x: float = 250.0 if unit_id == "guardian" else (130.0 if unit_id == "archer" else 85.0)
		var y: float = 55.0 + float(index % 5) * 56.0
		x -= float(index / 5) * 38.0
		var unit := UnitInstance.new(UnitData.new(unit_id, "ally"), Vector2(x, y))
		if descriptor is Dictionary:
			unit.set_progress(int(descriptor.get("level", 1)), float(descriptor.get("experience", 0.0)), float(descriptor.get("hp", unit.data.max_hp)))
		allies.append(unit)
	return allies

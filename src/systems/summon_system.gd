class_name SummonSystem
extends RefCounted

## Длинная лента режет частоту линий; линия юнитов компенсирует это двумя бойцами.
const UNIT_SUMMONS_PER_LINE := 2

func resolve(result: MusterResult, lines_override: Variant = null) -> Dictionary:
	var summoned: Array = []
	var gold: int = 0
	var bonus: float = 0.0
	var line_units: Dictionary = {}
	var line_counts: Dictionary = {}
	var gold_multiplier: float = 1.0
	var state := _run_state()
	if state != null:
		gold_multiplier = float(state.gold_line_multiplier())
	var lines: Array = result.winning_lines if lines_override == null else lines_override
	for line in lines:
		match line["effect"]:
			"unit":
				for _index in range(UNIT_SUMMONS_PER_LINE):
					summoned.append(line["symbol"])
				line_units[line["line"]] = line["symbol"]
				line_counts[line["line"]] = UNIT_SUMMONS_PER_LINE
			"gold":
				gold += roundi(float(line["amount"]) * gold_multiplier)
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
	var state := _run_state()
	for descriptor in unit_ids:
		var unit_id: String = descriptor if descriptor is String else descriptor["id"]
		var spawn_level: int = int(state.spawn_level_for(unit_id)) if state != null else 1
		var unit := UnitInstance.new(UnitData.new(unit_id, "ally"), Vector2.ZERO)
		if descriptor is Dictionary:
			unit.equipment = descriptor.get("equipment", {}).duplicate(true)
			unit.set_progress(int(descriptor.get("level", spawn_level)), float(descriptor.get("experience", 0.0)), float(descriptor.get("hp", unit.data.max_hp)))
		elif spawn_level > 1:
			unit.set_progress(spawn_level, 0.0, unit.data.max_hp)
		allies.append(unit)
	if existing.is_empty():
		FormationSystem.new().apply_allies(allies)
	else:
		FormationSystem.new().place_new_allies(existing, allies)
	return allies

func _run_state() -> Node:
	if Engine.get_main_loop() == null:
		return null
	if not Engine.get_main_loop().root.has_node("RunState"):
		return null
	return Engine.get_main_loop().root.get_node("RunState")

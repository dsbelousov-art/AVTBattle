class_name SummonSystem

func reinforcement(id: String) -> Dictionary:
	var data: Dictionary = BalanceData.get_data()["symbols"].get(id, {})
	match data.get("effect", ""):
		"unit":
			return {"units": [id, id], "gold": 0, "damage_bonus": 0.0}
		"gold", "charge":
			var gold := 0
			var bonus := 0.0
			if data["effect"] == "gold":
				gold = roundi(float(data["amount"]) * float(_run_state().gold_line_multiplier()))
			else:
				bonus = float(data["amount"])
			return {"units": [data["summon"]], "gold": gold, "damage_bonus": bonus}
	return {}

func resolve_lines(lines: Array) -> Dictionary:
	var units := []
	var gold := 0
	var bonus := 0.0
	for line in lines:
		var effect := reinforcement(line.symbol)
		units.append_array(effect.units)
		gold += effect.gold
		bonus += effect.damage_bonus
	var state := _run_state()
	state.add_gold(gold)
	state.damage_bonus += bonus
	return {"units": units, "gold": gold, "damage_bonus": bonus}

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

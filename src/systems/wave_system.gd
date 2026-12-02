class_name WaveSystem
extends RefCounted

func create_enemies(wave: int, run_number: int = 1) -> Array:
	var enemies: Array = []
	var wave_info := BalanceData.wave_data(wave)
	var scaling: Dictionary = BalanceData.get_data()["run_scaling"]
	var current_run := maxi(1, run_number)
	var extra := mini(int(scaling["max_extra_enemies"]), (current_run - 1) * int(scaling["extra_enemies_per_run"]))
	var enemy_level := mini(int(scaling["max_enemy_level"]), 1 + (current_run - 1) * int(scaling["enemy_levels_per_run"]))
	var counts: Dictionary = {}
	var regular_count: int = 0
	for unit_id in wave_info["enemies"]:
		var count := maxi(0, roundi((int(wave_info["enemies"][unit_id]) + extra) * float(scaling["enemy_count_multiplier"])))
		var selected_id := _boss_id(wave, current_run)
		if selected_id.is_empty():
			selected_id = unit_id
		counts[selected_id] = count
		regular_count += count
	var ranged_count := maxi(1, roundi(float(regular_count) * float(BalanceData.get_data()["battle"]["ranged_enemy_ratio"])))
	var index: int = 0
	for copy in range(ranged_count):
		enemies.append(_create_enemy("enemy_archer", index, enemy_level))
		index += 1
	for unit_id in counts:
		for copy in range(int(counts[unit_id])):
			enemies.append(_create_enemy(unit_id, index, enemy_level))
			index += 1
	return enemies

func total_hp(wave: int, run_number: int = 1) -> int:
	var result: int = 0
	for unit in create_enemies(wave, run_number):
		result += roundi(unit.data.max_hp)
	return result

func special_description(wave: int, run_number: int = 1) -> String:
	var boss_id := _boss_id(wave, run_number)
	if not boss_id.is_empty():
		var data := BalanceData.enemy_data(boss_id)
		var abilities: Array = []
		if data.has("aoe_interval"):
			abilities.append("AoE каждые %.1f сек" % float(data["aoe_interval"]))
		if data.has("summon_interval"):
			abilities.append("призыв каждые %.1f сек" % float(data["summon_interval"]))
		if data.has("enrage_threshold"):
			abilities.append("ярость при HP ниже %d%%" % roundi(float(data["enrage_threshold"]) * 100.0))
		return "%s: %s" % [data["name"], ", ".join(abilities)]
	match wave:
		3, 6:
			return "Бегуны обходят Стражей и атакуют дальнюю цель. Стрелки атакуют с расстояния."
		4, 7:
			return "Броневики получают на 20% меньше урона. Стрелки атакуют с расстояния."
		8, 9:
			return "Бегуны обходят Стражей. Броневики получают на 20% меньше урона. Стрелки атакуют с расстояния."
		_:
			return "Роевики сближаются, а вражеские Стрелки атакуют с расстояния."

func _boss_id(wave: int, run_number: int) -> String:
	var variants: Array = BalanceData.get_data()["boss_variants"].get(str(wave), [])
	if variants.is_empty():
		return ""
	return variants[clampi(run_number - 1, 0, variants.size() - 1)]

func _create_enemy(unit_id: String, index: int, enemy_level: int) -> UnitInstance:
	var row := index % 6
	var column := index / 6
	var position := Vector2(850.0 - float(column) * 44.0, 45.0 + float(row) * 50.0)
	var unit := UnitInstance.new(UnitData.new(unit_id, "enemy"), position)
	if enemy_level > 1:
		unit.set_progress(enemy_level, 0.0, unit.data.max_hp)
		unit.hp = unit.data.max_hp
	return unit

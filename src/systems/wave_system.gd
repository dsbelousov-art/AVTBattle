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
	for unit_id in wave_info["enemies"]:
		var count := maxi(0, int(wave_info["enemies"][unit_id]) + extra)
		var selected_id := resolved_enemy_id(str(unit_id), wave, current_run)
		counts[selected_id] = int(counts.get(selected_id, 0)) + count
	var index: int = 0
	for unit_id in counts:
		for copy in range(int(counts[unit_id])):
			enemies.append(_create_enemy(unit_id, index, enemy_level))
			index += 1
	FormationSystem.new().apply_enemies(enemies)
	return enemies

func total_hp(wave: int, run_number: int = 1) -> int:
	var result: int = 0
	for unit in create_enemies(wave, run_number):
		result += roundi(unit.data.max_hp)
	return result

func special_description(wave: int, run_number: int = 1) -> String:
	var bosses: Array = []
	var has_runner: bool = false
	var has_armor: bool = false
	for unit_id in BalanceData.wave_data(wave)["enemies"]:
		var data := BalanceData.enemy_data(resolved_enemy_id(str(unit_id), wave, run_number))
		if bool(data.get("boss", false)):
			var abilities: Array = []
			if data.has("aoe_interval"):
				abilities.append("AoE каждые %.1f сек" % float(data["aoe_interval"]))
			if data.has("summon_interval"):
				abilities.append("призыв каждые %.1f сек" % float(data["summon_interval"]))
			if data.has("enrage_threshold"):
				abilities.append("ярость при HP ниже %d%%" % roundi(float(data["enrage_threshold"]) * 100.0))
			bosses.append("%s: %s" % [data["name"], ", ".join(abilities)])
		else:
			has_runner = has_runner or str(data.get("target", "")) == "farthest_non_tank"
			has_armor = has_armor or float(data.get("armor", 0.0)) > 0.0
	if not bosses.is_empty():
		return "; ".join(bosses)
	var traits: Array = []
	if has_runner:
		traits.append("Вервольфы обходят Рыцарей и атакуют дальнюю цель")
	if has_armor:
		traits.append("Бронированные враги уменьшают получаемый урон")
	if not traits.is_empty():
		return ". ".join(traits) + "."
	return "Состав волны задаётся явно в редакторе; скрытые дополнительные юниты не добавляются."

func resolved_enemy_id(unit_id: String, wave: int, run_number: int) -> String:
	var variants: Array = BalanceData.get_data()["boss_variants"].get(str(wave), [])
	if not variants.is_empty() and unit_id == str(variants[0]):
		return _boss_id(wave, run_number)
	return unit_id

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

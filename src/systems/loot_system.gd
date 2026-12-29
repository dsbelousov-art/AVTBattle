class_name LootSystem
extends RefCounted

const RARITY_ORDER := ["gray", "green", "blue", "purple", "orange"]

func army_bonuses_from_roster(roster: Array) -> Dictionary:
	var totals := {"loot_quantity": 0.0, "loot_quality": 0.0, "sale_value": 0.0}
	for descriptor in roster:
		if descriptor is Dictionary:
			_add_equipment_totals(descriptor.get("equipment", {}), totals)
	return _capped_bonuses(totals)

func army_bonuses_from_units(units: Array) -> Dictionary:
	var totals := {"loot_quantity": 0.0, "loot_quality": 0.0, "sale_value": 0.0}
	for unit in units:
		if unit is UnitInstance and unit.side == "ally":
			_add_equipment_totals(unit.equipment, totals)
	return _capped_bonuses(totals)

func drop_count(base_chance: float, quantity_bonus: float) -> int:
	var expected := maxf(0.0, base_chance) * (1.0 + maxf(0.0, quantity_bonus))
	var count := floori(expected)
	if Services.rng().randf() < expected - count:
		count += 1
	return count

func resolve_after_battle(allies: Array, enemies: Array) -> Dictionary:
	var state := Services.run_state()
	allies = allies.filter(func(unit: UnitInstance) -> bool: return unit.summon_kind.is_empty())
	var drops := generate_drops(enemies, state.battle_loot_bonuses, state.wave, state.run_number, allies)
	state.pending_loot.clear()
	for item in drops:
		state.backpack.append(item)
		state.pending_loot.append(int(item["uid"]))
	var revived := 0
	var revive_slots := int(state.revive_count())
	if revive_slots > 0:
		for ally in allies:
			if revive_slots <= 0:
				break
			if ally is UnitInstance and ally.side == "ally" and not ally.is_alive():
				ally.hp = maxf(1.0, roundf(ally.data.max_hp * 0.35))
				revived += 1
				revive_slots -= 1
	var losses := recover_from_dead(allies)
	state.backpack.append_array(losses["recovered"])
	var healed := 0
	for ally in allies:
		if ally is UnitInstance and ally.side == "ally" and ally.is_alive():
			if ally.hp < ally.data.max_hp:
				healed += 1
			ally.hp = ally.data.max_hp
	state.loot_report = {
		"drops": drops,
		"recovered": losses["recovered"],
		"lost": losses["lost"],
		"units": losses["units"],
		"healed": healed,
		"revived": revived
	}
	return state.loot_report

func generate_drops(enemies: Array, bonuses: Dictionary, wave: int, run_number: int, allies: Array = []) -> Array:
	var result: Array = []
	var loot: Dictionary = BalanceData.get_data()["loot"]
	var quantity := float(bonuses.get("quantity", 0.0))
	var quality: float = float(bonuses.get("quality", 1.0))
	var sale := float(bonuses.get("sale", 1.0))
	var classes: Array = []
	for ally in allies:
		if ally is UnitInstance and ally.side == "ally" and not classes.has(ally.data.id):
			classes.append(ally.data.id)
	for enemy in enemies:
		if not enemy is UnitInstance or enemy.side != "enemy" or enemy.is_alive():
			continue
		var encounter_boss: bool = enemy.data.is_boss and BalanceData.is_boss_wave(wave) and enemy.data.id == BalanceData.boss_id_for_wave(wave, run_number)
		if encounter_boss:
			var boss_items: Array = []
			boss_items.append_array(_create_relics_for_boss(wave, sale, enemy.data.display_name))
			var boss_item := _create_item(true, quality, sale, wave, run_number, classes, enemy.data.display_name)
			boss_items.append(boss_item)
			for extra_roll in range(int(loot["boss_extra_rolls"])):
				var extra_count := drop_count(float(loot["boss_extra_chance"]) + float(_state().meta_boss_extra), quantity)
				for extra_item in range(extra_count):
					boss_items.append(_create_item(true, quality, sale, wave, run_number, classes, enemy.data.display_name))
			var has_legendary := boss_items.any(func(item: Dictionary) -> bool: return item["quality"] == "orange")
			if not has_legendary and int(_state().legendary_pity) >= int(loot["pity_bosses"]):
				var replacement := _create_item(true, quality, sale, wave, run_number, classes, enemy.data.display_name, "orange")
				var boss_index := boss_items.find(boss_item)
				if boss_index >= 0:
					boss_items[boss_index] = replacement
				else:
					boss_items.append(replacement)
				has_legendary = true
			_state().legendary_pity = 0 if has_legendary else int(_state().legendary_pity) + 1
			result.append_array(boss_items)
		elif enemy.data.is_boss:
			var elite_chance := float(loot.get("elite_drop_chance", loot["regular_drop_chance"])) + float(_state().meta_elite_drop)
			var elite_count := drop_count(elite_chance, quantity)
			for item_index in range(elite_count):
				result.append(_create_item(false, quality, sale, wave, run_number, classes, enemy.data.display_name))
		else:
			var count := drop_count(float(loot["regular_drop_chance"]), quantity)
			for item_index in range(count):
				result.append(_create_item(false, quality, sale, wave, run_number, classes, enemy.data.display_name))
	return result

func recover_from_dead(allies: Array) -> Dictionary:
	var recovered: Array = []
	var lost: Array = []
	var unit_reports: Array = []
	for unit in allies:
		if not unit is UnitInstance or unit.side != "ally" or unit.is_alive():
			continue
		var ordinary: Array = []
		var unit_recovered: Array = []
		var unit_lost: Array = []
		for slot_id in unit.equipment:
			var data: Variant = unit.equipment[slot_id]
			if not data is Dictionary:
				continue
			var item := ItemInstance.new(data)
			if item.is_legendary():
				unit_recovered.append(item.to_dict())
			else:
				ordinary.append(item.to_dict())
		for index in range(ordinary.size() - 1, 0, -1):
			var other: int = Services.rng().index(index + 1)
			var temporary: Dictionary = ordinary[index]
			ordinary[index] = ordinary[other]
			ordinary[other] = temporary
		var keep_count := ceili(float(ordinary.size()) / 2.0)
		for index in range(ordinary.size()):
			if index < keep_count:
				unit_recovered.append(ordinary[index])
			else:
				unit_lost.append(ordinary[index])
		if not unit_recovered.is_empty() or not unit_lost.is_empty():
			unit_reports.append({"unit": unit.data.display_name, "recovered": unit_recovered.duplicate(true), "lost": unit_lost.duplicate(true)})
		recovered.append_array(unit_recovered)
		lost.append_array(unit_lost)
		unit.equipment.clear()
	return {"recovered": recovered, "lost": lost, "units": unit_reports}

func _create_relics_for_boss(wave: int, sale_coefficient: float, source: String) -> Array:
	var result: Array = []
	var loot: Dictionary = BalanceData.get_data()["loot"]
	var state := _state()
	var dropped: Array = state.relics_dropped
	for template in loot.get("relics", []):
		if int(template.get("boss_wave", 0)) != wave:
			continue
		var relic_id := str(template.get("id", ""))
		if relic_id.is_empty() or dropped.has(relic_id):
			continue
		var quality := "orange" if wave >= BalanceData.campaign_waves() else "purple"
		var item := ItemInstance.new({
			"uid": int(state.next_item_uid),
			"type_id": str(template["type_id"]),
			"quality": quality,
			"item_level": maxi(1, wave),
			"stats": template.get("stats", {}).duplicate(true),
			"sale_coefficient": sale_coefficient * float(state.sale_multiplier()),
			"source": "Реликвия: %s" % source,
			"special": str(template.get("special", ""))
		})
		state.next_item_uid += 1
		dropped.append(relic_id)
		state.relics_dropped = dropped
		result.append(item.to_dict())
	return result

func create_starting_relic() -> Dictionary:
	var loot: Dictionary = BalanceData.get_data()["loot"]
	var templates: Array = loot.get("relics", [])
	if templates.is_empty():
		return {}
	var state := _state()
	var template: Dictionary = Services.rng().pick(templates)
	var relic_id := str(template.get("id", ""))
	var item := ItemInstance.new({
		"uid": int(state.next_item_uid),
		"type_id": str(template["type_id"]),
		"quality": "purple",
		"item_level": 5,
		"stats": template.get("stats", {}).duplicate(true),
		"sale_coefficient": float(state.sale_multiplier()),
		"source": "Реликварий",
		"special": str(template.get("special", ""))
	})
	state.next_item_uid += 1
	if not relic_id.is_empty() and not state.relics_dropped.has(relic_id):
		state.relics_dropped.append(relic_id)
	return item.to_dict()

func _create_item(is_boss: bool, quality_coefficient: float, sale_coefficient: float, wave: int, run_number: int, classes: Array, source: String, forced_quality: String = "") -> Dictionary:
	var loot: Dictionary = BalanceData.get_data()["loot"]
	var rarity := forced_quality if not forced_quality.is_empty() else _roll_quality(is_boss, quality_coefficient)
	rarity = apply_rarity_floor(rarity, is_boss)
	var type_id := _choose_type(classes)
	var type_data: Dictionary = loot["item_types"][type_id]
	var rarity_data: Dictionary = loot["rarities"][rarity]
	var item_level := maxi(1, wave + (run_number - 1) * int(loot["item_level_per_run"]))
	var scale := float(rarity_data["multiplier"]) * (1.0 + float(loot["item_level_stat_growth"]) * float(item_level - 1))
	var stats: Dictionary = {}
	for stat_id in type_data["stats"]:
		stats[stat_id] = float(type_data["stats"][stat_id]) * scale
	var affix_pool: Array = type_data["affixes"].duplicate()
	var affix_count := mini(int(rarity_data["affixes"]), affix_pool.size())
	for affix_index in range(affix_count):
		var pool_index: int = Services.rng().index(affix_pool.size())
		var affix_id: String = affix_pool[pool_index]
		affix_pool.remove_at(pool_index)
		var value := float(loot["affixes"][affix_id]["value"]) * scale
		stats[affix_id] = float(stats.get(affix_id, 0.0)) + value
	var special := ""
	if int(rarity_data["rank"]) >= 3:
		var special_pool: Array = loot["special_pools"].get(type_data.get("special_pool", ""), [])
		if not special_pool.is_empty():
			special = str(Services.rng().pick(special_pool))
	var stat_multiplier := float(_state().item_stat_multiplier())
	if not is_equal_approx(stat_multiplier, 1.0):
		for stat_id in stats:
			stats[stat_id] = float(stats[stat_id]) * stat_multiplier
	var item := ItemInstance.new({
		"uid": int(_state().next_item_uid),
		"type_id": type_id,
		"quality": rarity,
		"item_level": item_level,
		"stats": stats,
		"sale_coefficient": sale_coefficient * float(_state().sale_multiplier()),
		"source": source,
		"special": special
	})
	_state().next_item_uid += 1
	return item.to_dict()

func apply_rarity_floor(rarity: String, is_boss: bool) -> String:
	var state := Services.run_state()
	var floor_level := int(state.rarity_floor_level) if state != null else 0
	if floor_level >= 1 and rarity == "gray":
		rarity = "green"
	if floor_level >= 2 and is_boss and RARITY_ORDER.find(rarity) < RARITY_ORDER.find("purple"):
		rarity = "purple"
	return rarity

func _roll_quality(is_boss: bool, quality_coefficient: float) -> String:
	var rarities: Dictionary = BalanceData.get_data()["loot"]["rarities"]
	var weights: Dictionary = {}
	var total := 0.0
	for rarity in RARITY_ORDER:
		var data: Dictionary = rarities[rarity]
		var base := float(data["boss_weight"] if is_boss else data["regular_weight"])
		var weight := base * pow(maxf(1.0, quality_coefficient), float(data["rank"]))
		weights[rarity] = weight
		total += weight
	var roll: float = Services.rng().randf() * total
	for rarity in RARITY_ORDER:
		roll -= float(weights[rarity])
		if roll <= 0.0:
			return rarity
	return "purple" if is_boss else "gray"

func _choose_type(classes: Array) -> String:
	var types: Dictionary = BalanceData.get_data()["loot"]["item_types"]
	var pool: Array = types.keys()
	var smart_pool: Array = []
	for type_id in pool:
		var allowed := str(types[type_id].get("class", ""))
		if allowed.is_empty() or classes.has(allowed):
			smart_pool.append(type_id)
	if not smart_pool.is_empty() and Services.rng().randf() < float(BalanceData.get_data()["loot"]["smart_loot_chance"]):
		pool = smart_pool
	return str(Services.rng().pick(pool))

func _add_equipment_totals(equipment: Dictionary, totals: Dictionary) -> void:
	for slot_id in equipment:
		var data: Variant = equipment[slot_id]
		if not data is Dictionary:
			continue
		var stats: Dictionary = data.get("stats", {})
		for stat_id in totals:
			totals[stat_id] = float(totals[stat_id]) + float(stats.get(stat_id, 0.0))

func _capped_bonuses(totals: Dictionary) -> Dictionary:
	var caps: Dictionary = BalanceData.get_data()["loot"]["caps"]
	return {
		"quantity": minf(float(totals["loot_quantity"]), float(caps["quantity"])),
		"quality": minf(1.0 + float(totals["loot_quality"]), float(caps["quality"])),
		"sale": minf(1.0 + float(totals["sale_value"]), float(caps["sale"]))
	}

func _state() -> Node:
	return Services.run_state()

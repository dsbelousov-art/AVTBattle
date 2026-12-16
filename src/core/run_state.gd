extends Node

var gold: int = 0
var wave: int = 1
var ribbon: Array = []
var fee: int = 0
var multiplier: int = 1
var musters_left: int = 0
var damage_bonus: float = 0.0
var removals: int = 0
var seed: int = 0
var history: Array = []
var finished: bool = false
var won: bool = false
var run_number: int = 0
var redraws_left: int = 1
var meta_redraws: int = 0
var inherited_army: Array = []
var army_roster: Array = []
var final_army: Array = []
var backpack: Array = []
var pending_loot: Array = []
var loot_report: Dictionary = {}
var battle_loot_bonuses: Dictionary = {}
var next_item_uid: int = 1
var legendary_pity: int = 0
var loot_return: String = "result"
var spell_hand: Array = []
var next_spell_uid: int = 1
var extra_musters: int = 0
var extra_spell_slots: int = 0
var meta_item_stats: float = 0.0
var meta_gold_line: float = 0.0
var meta_experience: float = 0.0
var extra_defeat_treasury_ratio: float = 0.0
var retries_left: int = 0
var rarity_floor_level: int = 0
var meta_revive: int = 0
var meta_elite_drop: float = 0.0
var meta_boss_extra: float = 0.0
var meta_sale: float = 0.0
var meta_wave_reward: float = 0.0
var reliquary_level: int = 0
var class_levels: Dictionary = {}
var relics_dropped: Array = []
var campaign_deposited: bool = false
var treasury_earned: int = 0
var campaign_started_msec: int = 0
var campaign_duration: float = 0.0
var wave_snapshot: Dictionary = {}

func start_run(requested_seed: int = 0) -> void:
	var data := BalanceData.get_data()
	gold = int(data["run"]["starting_gold"])
	wave = 1
	ribbon = data["run"]["starting_ribbon"].duplicate()
	fee = 0
	multiplier = 1
	extra_musters = 0
	extra_spell_slots = 0
	meta_item_stats = 0.0
	meta_gold_line = 0.0
	meta_experience = 0.0
	extra_defeat_treasury_ratio = 0.0
	retries_left = 0
	rarity_floor_level = 0
	meta_revive = 0
	meta_elite_drop = 0.0
	meta_boss_extra = 0.0
	meta_sale = 0.0
	meta_wave_reward = 0.0
	reliquary_level = 0
	meta_redraws = 0
	redraws_left = max_redraws()
	class_levels = {}
	musters_left = max_musters_per_wave()
	damage_bonus = 0.0
	removals = 0
	history = []
	finished = false
	won = false
	run_number = 1
	inherited_army = []
	army_roster = data["run"]["starting_army"].duplicate()
	final_army = []
	backpack = []
	pending_loot = []
	loot_report = {}
	battle_loot_bonuses = {"quantity": 0.0, "quality": 1.0, "sale": 1.0}
	next_item_uid = 1
	legendary_pity = 0
	loot_return = "result"
	spell_hand = []
	next_spell_uid = 1
	relics_dropped = []
	campaign_deposited = false
	treasury_earned = 0
	campaign_started_msec = Time.get_ticks_msec()
	campaign_duration = 0.0
	seed = Services.rng().start_run(requested_seed)
	Services.events().gold_changed.emit(gold)
	Services.events().wave_changed.emit(wave)
	Services.events().ribbon_changed.emit()
	Services.events().challenge_changed.emit(fee, multiplier)

func choose_challenge(requested_fee: int) -> bool:
	if requested_fee == 0:
		fee = 0
		multiplier = 1
		Services.events().challenge_changed.emit(fee, multiplier)
		return true
	var minimum := int(BalanceData.get_data()["challenges"][0]["fee"])
	if gold < minimum:
		fee = 0
		multiplier = 1
		Services.events().challenge_changed.emit(fee, multiplier)
		return true
	for challenge in BalanceData.get_data()["challenges"]:
		if int(challenge["fee"]) == requested_fee and gold >= requested_fee:
			fee = requested_fee
			multiplier = int(challenge["multiplier"])
			gold -= fee
			Services.events().gold_changed.emit(gold)
			Services.events().challenge_changed.emit(fee, multiplier)
			return true
	return false

func add_gold(amount: int) -> void:
	gold = maxi(0, gold + amount)
	Services.events().gold_changed.emit(gold)

func max_musters_per_wave() -> int:
	return int(BalanceData.get_data()["run"]["musters_per_wave"]) + extra_musters

func max_spell_hand() -> int:
	var base := int(BalanceData.get_data()["spell_shop"]["hand_size"])
	return base + extra_spell_slots

func spawn_level_for(unit_id: String) -> int:
	return maxi(1, int(class_levels.get(unit_id, 1)))

func max_redraws() -> int:
	return 1 + meta_redraws

func can_redraw() -> bool:
	return redraws_left > 0

func consume_redraw() -> bool:
	if redraws_left <= 0:
		return false
	redraws_left -= 1
	return true

func item_stat_multiplier() -> float:
	return 1.0 + meta_item_stats

func gold_line_multiplier() -> float:
	return 1.0 + meta_gold_line

func experience_multiplier() -> float:
	return 1.0 + meta_experience

func revive_count() -> int:
	return maxi(0, meta_revive)

func sale_multiplier() -> float:
	return 1.0 + meta_sale

func wave_reward(wave: int) -> int:
	return roundi(float(BalanceData.wave_reward(wave)) * (1.0 + meta_wave_reward))

func enemy_power() -> float:
	for challenge in BalanceData.get_data()["challenges"]:
		if int(challenge["fee"]) == fee:
			return float(challenge.get("enemy_power", 1.0))
	return 1.0

func next_muster_cost() -> int:
	var costs: Array = BalanceData.get_data()["run"]["muster_costs"]
	var index := max_musters_per_wave() - musters_left
	return int(costs[index]) if index >= 0 and index < costs.size() else 0

func pay_muster() -> bool:
	var cost := next_muster_cost()
	if gold < cost:
		return false
	add_gold(-cost)
	return true

func reset_wave() -> void:
	fee = 0
	multiplier = 1
	musters_left = max_musters_per_wave()
	damage_bonus = 0.0
	redraws_left = max_redraws()
	Services.events().challenge_changed.emit(fee, multiplier)

func campaign_elapsed_seconds() -> float:
	if campaign_duration > 0.0:
		return campaign_duration
	if campaign_started_msec <= 0:
		return 0.0
	return maxf(0.0, float(Time.get_ticks_msec() - campaign_started_msec) / 1000.0)

func freeze_campaign_clock() -> void:
	campaign_duration = campaign_elapsed_seconds()

func record_wave(result: BattleResult, reward_delta: int) -> void:
	history.append({
		"wave": wave,
		"victory": result.victory,
		"duration": result.duration,
		"fee": fee,
		"multiplier": multiplier,
		"gold_after": gold,
		"reward_delta": reward_delta,
		"survivors": result.surviving_allies,
		"enemies_left": result.remaining_enemies,
		"loot_count": pending_loot.size(),
		"equipment_lost": int(loot_report.get("lost", []).size()),
		"reason": result.reason
	})

func should_end_run(victory: bool, _surviving_allies: int) -> bool:
	return not victory

func campaign_treasury_amount() -> int:
	if won:
		return maxi(0, gold)
	return defeat_treasury_amount()

func defeat_treasury_amount() -> int:
	var campaign: Dictionary = BalanceData.get_data().get("campaign", {})
	var ratio := float(campaign.get("defeat_treasury_ratio", 0.2)) + extra_defeat_treasury_ratio
	var per_wave := int(campaign.get("defeat_treasury_per_wave", 10))
	var cap := int(campaign.get("defeat_treasury_cap", 300))
	var cleared := maxi(0, wave - 1)
	return mini(cap, floori(float(gold) * ratio) + per_wave * cleared)

func store_wave_snapshot() -> void:
	wave_snapshot = {
		"wave": wave,
		"gold": gold,
		"army_roster": army_roster.duplicate(true),
		"spell_hand": spell_hand.duplicate(true),
		"backpack": backpack.duplicate(true),
		"next_item_uid": next_item_uid,
		"next_spell_uid": next_spell_uid,
		"legendary_pity": legendary_pity,
		"battle_loot_bonuses": battle_loot_bonuses.duplicate(true),
		"pending_loot": pending_loot.duplicate(),
		"loot_report": loot_report.duplicate(true),
		"history_size": history.size()
	}

func can_retry_wave() -> bool:
	return retries_left > 0 and not wave_snapshot.is_empty() and int(wave_snapshot.get("wave", wave)) == wave

func retry_wave() -> bool:
	if not can_retry_wave():
		return false
	var snapshot := wave_snapshot
	retries_left -= 1
	gold = int(snapshot["gold"])
	army_roster = (snapshot["army_roster"] as Array).duplicate(true)
	spell_hand = (snapshot["spell_hand"] as Array).duplicate(true)
	backpack = (snapshot["backpack"] as Array).duplicate(true)
	next_item_uid = int(snapshot["next_item_uid"])
	next_spell_uid = int(snapshot["next_spell_uid"])
	legendary_pity = int(snapshot["legendary_pity"])
	battle_loot_bonuses = (snapshot["battle_loot_bonuses"] as Dictionary).duplicate(true)
	pending_loot = (snapshot["pending_loot"] as Array).duplicate()
	loot_report = (snapshot["loot_report"] as Dictionary).duplicate(true)
	while history.size() > int(snapshot["history_size"]):
		history.pop_back()
	finished = false
	won = false
	final_army = []
	campaign_deposited = false
	treasury_earned = 0
	reset_wave()
	Services.events().gold_changed.emit(gold)
	Services.events().ribbon_changed.emit()
	Services.events().spells_changed.emit()
	return true

func advance_wave() -> void:
	wave += 1
	reset_wave()
	Services.events().wave_changed.emit(wave)

func normalize_army() -> void:
	for index in range(army_roster.size()):
		if army_roster[index] is String:
			var unit_id: String = army_roster[index]
			army_roster[index] = {
				"id": unit_id,
				"hp": float(BalanceData.ally_data(unit_id)["hp"]),
				"level": 1,
				"experience": 0.0,
				"equipment": {}
			}
		elif army_roster[index] is Dictionary and not army_roster[index].has("equipment"):
			army_roster[index]["equipment"] = {}

func apply_meta(meta: Dictionary) -> void:
	normalize_army()
	var upgrades: Dictionary = meta.get("upgrades", {})
	extra_musters = int(upgrades.get("extra_muster", 0))
	extra_spell_slots = int(upgrades.get("spell_slots", 0)) * int(BalanceData.meta_upgrade("spell_slots").get("effect_per_level", 1))
	meta_item_stats = float(upgrades.get("forge", 0)) * float(BalanceData.meta_upgrade("forge").get("effect_per_level", 0.08))
	meta_gold_line = float(upgrades.get("jeweler", 0)) * float(BalanceData.meta_upgrade("jeweler").get("effect_per_level", 0.25))
	meta_experience = float(upgrades.get("mentor", 0)) * float(BalanceData.meta_upgrade("mentor").get("effect_per_level", 0.25))
	extra_defeat_treasury_ratio = float(upgrades.get("insurance", 0)) * float(BalanceData.meta_upgrade("insurance").get("effect_per_level", 0.1))
	retries_left = int(upgrades.get("second_chance", 0))
	rarity_floor_level = int(upgrades.get("guarantee", 0))
	meta_revive = int(upgrades.get("hospital", 0))
	var trophies := int(upgrades.get("trophies", 0))
	meta_elite_drop = float(trophies) * float(BalanceData.meta_upgrade("trophies").get("effect_per_level", 0.1))
	meta_boss_extra = float(trophies) * float(BalanceData.meta_upgrade("trophies").get("effect_per_level", 0.1)) * 1.5
	meta_sale = float(upgrades.get("appraiser", 0)) * float(BalanceData.meta_upgrade("appraiser").get("effect_per_level", 0.2))
	meta_wave_reward = float(upgrades.get("generous", 0)) * float(BalanceData.meta_upgrade("generous").get("effect_per_level", 0.1))
	reliquary_level = int(upgrades.get("reliquary", 0))
	meta_redraws = int(upgrades.get("column_redraw", 0)) * int(BalanceData.meta_upgrade("column_redraw").get("effect_per_level", 1))
	class_levels = {}
	for unit_id in ["guardian", "archer", "healer", "lancer"]:
		var class_upgrade := int(upgrades.get("barracks_%s" % unit_id, 0))
		class_levels[unit_id] = 1 + class_upgrade
	var starting_gold_bonus := int(upgrades.get("war_chest", 0)) * int(BalanceData.meta_upgrade("war_chest").get("effect_per_level", 20))
	if starting_gold_bonus > 0:
		add_gold(starting_gold_bonus)
	_set_roster_levels()
	if reliquary_level > 0:
		var relic := LootSystem.new().create_starting_relic()
		if not relic.is_empty():
			backpack.append(relic)
	musters_left = max_musters_per_wave()
	redraws_left = max_redraws()

func _set_roster_levels() -> void:
	for index in range(army_roster.size()):
		var descriptor: Variant = army_roster[index]
		if not descriptor is Dictionary:
			continue
		var target_level := spawn_level_for(str(descriptor["id"]))
		if target_level <= 1:
			continue
		var unit := UnitInstance.new(UnitData.new(str(descriptor["id"]), "ally"))
		unit.equipment = descriptor.get("equipment", {}).duplicate(true)
		unit.set_progress(target_level, 0.0, unit.data.max_hp)
		descriptor["level"] = unit.level
		descriptor["experience"] = 0.0
		descriptor["hp"] = unit.data.max_hp
		army_roster[index] = descriptor

func serialize() -> Dictionary:
	return {
		"run_number": run_number,
		"seed": seed,
		"gold": gold,
		"wave": wave,
		"ribbon": ribbon.duplicate(),
		"fee": fee,
		"multiplier": multiplier,
		"musters_left": musters_left,
		"extra_musters": extra_musters,
		"extra_spell_slots": extra_spell_slots,
		"meta_item_stats": meta_item_stats,
		"meta_gold_line": meta_gold_line,
		"meta_experience": meta_experience,
		"extra_defeat_treasury_ratio": extra_defeat_treasury_ratio,
		"retries_left": retries_left,
		"rarity_floor_level": rarity_floor_level,
		"meta_revive": meta_revive,
		"meta_elite_drop": meta_elite_drop,
		"meta_boss_extra": meta_boss_extra,
		"meta_sale": meta_sale,
		"meta_wave_reward": meta_wave_reward,
		"reliquary_level": reliquary_level,
		"class_levels": class_levels.duplicate(true),
		"meta_redraws": meta_redraws,
		"redraws_left": redraws_left,
		"damage_bonus": damage_bonus,
		"removals": removals,
		"history": history.duplicate(true),
		"finished": finished,
		"won": won,
		"inherited_army": inherited_army.duplicate(true),
		"army_roster": army_roster.duplicate(true),
		"final_army": final_army.duplicate(true),
		"backpack": backpack.duplicate(true),
		"pending_loot": pending_loot.duplicate(),
		"loot_report": loot_report.duplicate(true),
		"battle_loot_bonuses": battle_loot_bonuses.duplicate(true),
		"next_item_uid": next_item_uid,
		"legendary_pity": legendary_pity,
		"loot_return": loot_return,
		"spell_hand": spell_hand.duplicate(true),
		"next_spell_uid": next_spell_uid,
		"relics_dropped": relics_dropped.duplicate(),
		"campaign_deposited": campaign_deposited,
		"treasury_earned": treasury_earned
	}

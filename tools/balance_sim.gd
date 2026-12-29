extends SceneTree

var RunState: Node
var RNG: Node
var EventBus: Node
var GameState: Node
var _runs: int = 300
var _strategies: Array = ["front", "archers"]
var _meta_campaigns: int = 0
var _preview_loot: bool = false
var _self_check_only: bool = false
var _skip_checks: bool = false
var _army_cap: int = 0
var _late_army: int = 0
var _late_army_wave: int = 11
var _magic_check_only: bool = false
var _preview_magic: bool = false
var _self_check_ok: bool = false
var _failures: Array = []
var _section: String = "main"
var _completed: Dictionary = {}
var _summons := SummonSystem.new()
var _waves := WaveSystem.new()
var _army_save := ArmySaveSystem.new()
var _loot := LootSystem.new()
var _inventory := InventorySystem.new()

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	EventBus = root.get_node("EventBus")
	RNG = root.get_node("RNG")
	RunState = root.get_node("RunState")
	GameState = root.get_node("GameState")
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--runs="):
			_runs = maxi(1, int(argument.trim_prefix("--runs=")))
		elif argument.begins_with("--strategies="):
			var requested: Array = argument.trim_prefix("--strategies=").split(",", false)
			_strategies = requested.filter(func(name: String) -> bool: return name in ["front", "archers"])
			if _strategies.is_empty():
				_strategies = ["front", "archers"]
		elif argument.begins_with("--meta-campaigns="):
			_meta_campaigns = maxi(0, int(argument.trim_prefix("--meta-campaigns=")))
		elif argument == "--preview-loot":
			_preview_loot = true
		elif argument == "--self-check-only":
			_self_check_only = true
		elif argument == "--skip-checks":
			_skip_checks = true
		elif argument.begins_with("--army-cap="):
			_army_cap = maxi(0, int(argument.trim_prefix("--army-cap=")))
		elif argument.begins_with("--late-army="):
			_late_army = maxi(0, int(argument.trim_prefix("--late-army=")))
		elif argument.begins_with("--late-army-wave="):
			_late_army_wave = maxi(1, int(argument.trim_prefix("--late-army-wave=")))
		elif argument == "--magic-check-only":
			_magic_check_only = true
		elif argument == "--preview-magic":
			_preview_magic = true
	if _magic_check_only:
		print("Проверка магии...")
		_section = "magic"
		_magic_self_check()
		await process_frame
		await process_frame
		if _failures.is_empty():
			print("OK. Проверки магии завершены.")
			quit()
		else:
			printerr("Проверки магии не пройдены (%d ошибок)." % _failures.size())
			quit(1)
		return
	if not _skip_checks:
		print("Проверка контрактов...")
		await _self_check()
		if not _self_check_ok:
			printerr("Самопроверка не пройдена (%d ошибок) — отчёт не строится." % _failures.size())
			quit(1)
			return
	if _self_check_only:
		# Освобождаем тестовые сцены и даём аудиосерверу завершить воспроизведение.
		await create_timer(0.15).timeout
		print("OK. Все проверки завершены.")
		quit()
		return
	if _preview_loot:
		_show_loot_preview()
		return
	if _preview_magic:
		_show_magic_preview()
		return
	print("OK. Кампаний на стратегию: %d • волн в кампании: %d" % [_runs, BalanceData.campaign_waves()])
	var report := {"campaigns_per_strategy": _runs, "waves": BalanceData.campaign_waves(), "strategies": {}}
	for strategy in _strategies:
		var started := Time.get_ticks_msec()
		var strategy_report := _simulate_strategy(strategy)
		strategy_report.erase("final_army")
		strategy_report.erase("final_backpack")
		report["strategies"][strategy] = strategy_report
		print("Стратегия %s завершена за %.2f сек" % [strategy, (Time.get_ticks_msec() - started) / 1000.0])
		_print_summary(strategy, strategy_report)
	if _meta_campaigns > 0:
		report["meta"] = _simulate_meta_progression(_meta_campaigns)
		_print_meta_summary(report["meta"])
	var file := FileAccess.open("res://tools/balance_report.json", FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(report, "\t"))
		print("Отчёт: res://tools/balance_report.json")
	else:
		push_error("Не удалось записать отчёт")
	quit()

func _check(condition: bool, message: String = "") -> void:
	if condition:
		return
	var label := "%s: %s" % [_section, message if not message.is_empty() else "нарушен контракт"]
	_failures.append(label)
	push_error("Проверка не пройдена: %s" % label)

func _simulate_strategy(strategy: String, meta: Dictionary = {}) -> Dictionary:
	var wave_count := BalanceData.campaign_waves()
	var wave_stats: Array = []
	for index in range(wave_count):
		wave_stats.append({"attempts": 0, "wins": 0, "gold_total": 0, "battle_seconds": 0.0, "units_lost": 0, "loot_total": 0, "legendary_total": 0, "loot_gold_total": 0, "army_total": 0})
	var distribution: Dictionary = {}
	var campaign_wins: int = 0
	var reached_total: float = 0.0
	var duration_total: float = 0.0
	var win_duration_total: float = 0.0
	var deposited_total: float = 0.0
	for campaign_index in range(1, _runs + 1):
		var campaign := _simulate_campaign(strategy, campaign_index, meta)
		if bool(campaign["won"]):
			campaign_wins += 1
			win_duration_total += float(campaign["duration"])
		reached_total += float(campaign["reached_wave"])
		duration_total += float(campaign["duration"])
		deposited_total += float(campaign["deposited_gold"])
		var reached_key := str(int(campaign["reached_wave"]))
		distribution[reached_key] = int(distribution.get(reached_key, 0)) + 1
		for entry in campaign["waves"]:
			var target: Dictionary = wave_stats[int(entry["wave"]) - 1]
			target["attempts"] += int(entry["attempts"])
			target["wins"] += int(entry["wins"])
			target["gold_total"] += int(entry["gold_total"])
			target["battle_seconds"] += float(entry["battle_seconds"])
			target["units_lost"] += int(entry["units_lost"])
			target["loot_total"] += int(entry["loot_total"])
			target["legendary_total"] += int(entry["legendary_total"])
			target["loot_gold_total"] += int(entry["loot_gold_total"])
			target["army_total"] += int(entry["army_size"])
		if campaign_index % 50 == 0:
			print("  %s: %d / %d" % [strategy, campaign_index, _runs])
	return {
		"campaign_win_rate": float(campaign_wins) / _runs,
		"average_reached_wave": reached_total / _runs,
		"average_estimated_minutes": duration_total / _runs / 60.0,
		"average_win_minutes": win_duration_total / maxi(1, campaign_wins) / 60.0,
		"average_deposited_gold": deposited_total / _runs,
		"reached_wave_distribution": distribution,
		"waves": _format_wave_stats(wave_stats),
		"final_army": RunState.army_roster,
		"final_backpack": RunState.backpack,
		"next_item_uid": RunState.next_item_uid,
		"legendary_pity": RunState.legendary_pity
	}

func _simulate_campaign(strategy: String, fixed_seed: int, meta: Dictionary = {}) -> Dictionary:
	RunState.start_run(fixed_seed)
	RunState.run_number = 1
	RunState.inherited_army = []
	RunState.army_roster = BalanceData.get_data()["run"]["starting_army"].duplicate()
	RunState.backpack = []
	RunState.relics_dropped = []
	RunState.normalize_army()
	RunState.apply_meta(meta)
	var wave_stats: Array = []
	var campaign_duration: float = 0.0
	var reached_wave: int = 1
	var campaign_won: bool = false
	while RunState.wave <= BalanceData.campaign_waves():
		RunState.choose_difficulty(0)
		var wave: int = int(RunState.wave)
		reached_wave = wave
		var stats := {
			"wave": wave, "attempts": 1, "wins": 0, "gold_total": 0,
			"battle_seconds": 0.0, "units_lost": 0, "loot_total": 0,
			"legendary_total": 0, "loot_gold_total": 0, "army_size": 0
		}
		if _late_army > 0 and wave >= _late_army_wave:
			_inflate_army(_late_army)
		var allies := _summons.create_allies(RunState.army_roster)
		var muster_count: int = int(RunState.max_musters_per_wave())
		var drum := preload("../src/systems/ribbon_system.gd").new()
		for muster_index in range(muster_count):
			if not drum.spin():
				break
			var effects := _summons.resolve_lines(drum.awarded)
			allies.append_array(_summons.create_allies(effects.units, allies))
			campaign_duration += float(BalanceData.get_data().timing.muster_seconds)
			if drum.redraws_left and drum.awarded.is_empty():
				var target := "archer" if strategy == "archers" else "guardian"
				var column := 0
				var fewest := 4
				for col in range(3):
					var count := 0
					for row in range(3):
						if drum.result.grid[row*3+col] == target:
							count += 1
					if count < fewest:
						fewest = count
						column = col
				if drum.spin(column):
					effects = _summons.resolve_lines(drum.awarded)
					allies.append_array(_summons.create_allies(effects.units, allies))
					campaign_duration += float(BalanceData.get_data().timing.muster_seconds)
		RunState.musters_left = 0
		if _army_cap > 0 and allies.size() > _army_cap:
			allies.resize(_army_cap)
		stats["army_size"] = allies.size()
		RunState.battle_loot_bonuses = _loot.army_bonuses_from_units(allies)
		for entry in RunState.spell_hand:
			var spell := MagicSystem.spell_data(str(entry["id"]))
			if spell.get("effect", "") == "loot":
				RunState.battle_loot_bonuses["quantity"] = float(RunState.battle_loot_bonuses["quantity"]) + float(spell["quantity"])
		var battle := BattleSystem.new()
		battle.record_events = false
		battle.setup(allies, _waves.create_enemies(wave, 1, RunState.enemy_power()), RunState.damage_bonus, RunState.enemy_power())
		var magic := MagicSystem.new(false)
		magic.apply_passives(battle)
		_bot_cast_spells(battle, magic)
		var tick := float(BalanceData.get_data()["battle"]["tick_seconds"])
		while not battle.finished:
			battle.step(tick)
		var result := battle.get_result()
		magic.finish_wave()
		var loot_report := _loot.resolve_after_battle(allies, battle.enemies)
		RunState.army_roster = _army_save.snapshot(allies)
		_bot_equip(wave + 1)
		var gray_sale := _inventory.sell_all_gray()
		stats["wins"] = int(result.victory)
		stats["loot_total"] = int(loot_report["drops"].size())
		stats["legendary_total"] = int(loot_report["drops"].filter(func(item: Dictionary) -> bool: return item["quality"] == "orange").size())
		stats["loot_gold_total"] = int(gray_sale.get("total", 0))
		var gold_delta: int = RunState.victory_gold(result.victory)
		RunState.add_gold(gold_delta)
		RunState.record_wave(result, gold_delta)
		stats["gold_total"] = RunState.gold
		stats["battle_seconds"] = result.duration
		stats["units_lost"] = maxi(0, allies.size() - result.surviving_allies)
		var timing: Dictionary = BalanceData.get_data()["timing"]
		campaign_duration += result.duration + float(timing["estimated_decision_seconds_per_wave"])
		campaign_duration += float(timing.get("estimated_loot_seconds_per_wave", 0.0))
		wave_stats.append(stats)
		if not result.victory:
			break
		if BalanceData.is_final_wave(wave):
			campaign_won = true
			break
		campaign_duration += float(timing.get("estimated_shop_seconds_per_wave", 0.0))
		_bot_shop()
		RunState.advance_wave()
	return {
		"won": campaign_won,
		"reached_wave": reached_wave,
		"deposited_gold": RunState.gold if campaign_won else RunState.defeat_treasury_amount(),
		"duration": campaign_duration,
		"waves": wave_stats,
		"final_army": RunState.army_roster.duplicate(true),
		"final_backpack": RunState.backpack.duplicate(true),
		"next_item_uid": RunState.next_item_uid,
		"legendary_pity": RunState.legendary_pity
	}

func _simulate_meta_progression(campaigns: int) -> Dictionary:
	var treasury: int = 0
	var upgrades: Dictionary = {}
	var history: Array = []
	var priority := ["barracks_archer", "barracks_guardian", "barracks_healer", "extra_muster", "spell_slots", "forge", "guarantee", "hospital", "jeweler", "trophies", "war_chest", "insurance", "appraiser", "generous", "barracks_lancer", "mentor", "reliquary", "second_chance", "column_redraw"]
	for index in range(campaigns):
		var result := _simulate_campaign("front", 2000 + index, {"upgrades": upgrades})
		treasury += int(result["deposited_gold"])
		var purchases: Array = []
		var changed := true
		while changed:
			changed = false
			for upgrade_id in priority:
				var definition := BalanceData.meta_upgrade(upgrade_id)
				if definition.is_empty():
					continue
				var level := int(upgrades.get(upgrade_id, 0))
				var costs: Array = definition.get("costs", [])
				if level >= int(definition.get("max_level", 0)) or level >= costs.size():
					continue
				var cost := int(costs[level])
				if treasury < cost:
					continue
				treasury -= cost
				upgrades[upgrade_id] = level + 1
				purchases.append("%s %d" % [str(definition.get("name", upgrade_id)), level + 1])
				changed = true
		history.append({
			"campaign": index + 1,
			"won": bool(result["won"]),
			"reached_wave": int(result["reached_wave"]),
			"deposited": int(result["deposited_gold"]),
			"purchases": purchases,
			"treasury_after": treasury,
			"upgrades": upgrades.duplicate(true)
		})
	return {"campaigns": campaigns, "history": history, "final_treasury": treasury, "upgrades": upgrades}

func _print_meta_summary(data: Dictionary) -> void:
	print("\n=== МЕТА-ПРОГРЕССИЯ: %d кампаний подряд ===" % int(data["campaigns"]))
	for entry in data["history"]:
		print("Кампания %d: %s, волна %d, в казну %d, покупки: %s" % [
			int(entry["campaign"]), "победа" if entry["won"] else "поражение",
			int(entry["reached_wave"]), int(entry["deposited"]),
			", ".join(entry["purchases"]) if not entry["purchases"].is_empty() else "—"
		])
	print("Итог: казна %d • улучшения %s" % [int(data["final_treasury"]), JSON.stringify(data["upgrades"])])
	print("")

func _inflate_army(target: int) -> void:
	if RunState.army_roster.size() >= target:
		return
	var source: Array = RunState.army_roster.duplicate(true)
	if source.is_empty():
		return
	while RunState.army_roster.size() < target:
		var pick: Dictionary = source[Services.rng().index(source.size())].duplicate(true)
		RunState.army_roster.append(pick)

func _bot_shop() -> void:
	var shop := ShopSystem.new()
	while RunState.ribbon.size() > int(BalanceData.get_data()["run"]["min_ribbon_size"]):
		var empty_index: int = RunState.ribbon.find("empty")
		if empty_index < 0 or RunState.gold < shop.removal_cost():
			break
		shop.remove_symbol(empty_index)
	var safety: int = 0
	while RunState.gold > 40 and RunState.ribbon.size() < int(BalanceData.get_data()["run"]["max_ribbon_size"]) and safety < 20:
		safety += 1
		var purchased: bool = false
		for index in range(shop.offers.size()):
			var offer: Dictionary = shop.offers[index]
			if offer["purchased"] or offer["symbol"] not in ["guardian", "archer", "healer"]:
				continue
			if RunState.gold >= int(offer["price"]):
				shop.buy_offer(index)
				purchased = true
				break
		if not purchased and RunState.gold > 60:
			for index in range(shop.offers.size()):
				var gold_offer: Dictionary = shop.offers[index]
				if gold_offer["purchased"] or gold_offer["symbol"] != "gold":
					continue
				if RunState.gold >= int(gold_offer["price"]) + 30:
					shop.buy_offer(index)
					purchased = true
					break
		if not purchased:
			break
	_bot_buy_spells()

func _bot_buy_spells() -> void:
	if RunState.spell_hand.size() >= RunState.max_spell_hand():
		return
	var magic := MagicSystem.new()
	var order: Array = []
	for index in range(magic.offers.size()):
		var data := MagicSystem.spell_data(str(magic.offers[index]["spell"]))
		order.append({"index": index, "passive": data.get("type", "") == "passive", "price": int(magic.offers[index]["price"])})
	order.sort_custom(func(first: Dictionary, second: Dictionary) -> bool:
		if first["passive"] != second["passive"]:
			return first["passive"]
		return first["price"] < second["price"]
	)
	for entry in order:
		if RunState.spell_hand.size() >= RunState.max_spell_hand():
			break
		if RunState.gold < int(entry["price"]) + 15:
			continue
		magic.buy_offer(int(entry["index"]))

func _bot_cast_spells(battle: BattleSystem, magic: MagicSystem) -> void:
	var enemy_center := _center_of(battle.enemies)
	var ally_center := _center_of(battle.allies)
	for index in range(RunState.spell_hand.size()):
		var entry: Dictionary = RunState.spell_hand[index]
		if bool(entry.get("used", false)):
			continue
		var data := MagicSystem.spell_data(str(entry["id"]))
		if data.get("type", "") == "passive":
			continue
		var target := enemy_center
		match str(data.get("effect", "")):
			"heal_area", "dome":
				target = ally_center
			"wall":
				target = (ally_center + enemy_center) * 0.5
			"shuffle":
				target = Vector2.ZERO
		if data.get("type", "") == "target":
			magic.use_spell(index, battle, target)
		else:
			magic.use_spell(index, battle, Vector2.ZERO)

func _center_of(units: Array) -> Vector2:
	var total := Vector2.ZERO
	var count := 0
	for unit in units:
		if unit is UnitInstance and unit.is_alive():
			total += unit.position
			count += 1
	return total / maxf(1.0, float(count))

func _bot_equip(next_wave: int) -> void:
	for unit_index in range(RunState.army_roster.size()):
		var descriptor: Dictionary = RunState.army_roster[unit_index]
		var unit_id := str(descriptor.get("id", ""))
		for slot_id in InventorySystem.SLOTS:
			var current: Variant = descriptor.get("equipment", {}).get(slot_id, null)
			var best_uid := -1
			var best_score := ItemInstance.new(current).power_score() if current is Dictionary else -1.0
			for data in RunState.backpack:
				var item := ItemInstance.new(data)
				if item.slot() != slot_id or not item.compatible_with(unit_id):
					continue
				var score := item.power_score() + _situational_bonus(item, next_wave)
				if score > best_score + 0.001:
					best_score = score
					best_uid = item.uid
			if best_uid >= 0:
				_inventory.equip(unit_index, best_uid)

func _situational_bonus(item: ItemInstance, next_wave: int) -> float:
	var special := item.special_id()
	if special.is_empty():
		return 0.0
	var wave := clampi(next_wave, 1, BalanceData.campaign_waves())
	var enemies: Dictionary = BalanceData.wave_data(wave)["enemies"]
	var enemy_count := 0
	for count in enemies.values():
		enemy_count += int(count)
	var boss := BalanceData.is_boss_wave(wave)
	var armored := enemies.has("armored") or enemies.has("colossus") or enemies.has("juggernaut")
	var ranged := enemies.has("enemy_archer") or enemies.has("collector") or enemies.has("dark_priest")
	var runner := enemies.has("runner") or enemies.has("puppeteer")
	match special:
		"armor_breaker":
			return 40.0 if armored or boss else 0.0
		"giant_slayer":
			return 50.0 if boss else 0.0
		"backline_hunter":
			return 45.0 if ranged or runner else 0.0
		"bulwark":
			return 35.0 if boss or ranged else 0.0
		"ward":
			return 30.0 if boss else 0.0
		"chain":
			return 30.0 if enemy_count >= 5 else 0.0
	return 0.0

func _format_wave_stats(stats: Array) -> Array:
	var result: Array = []
	for index in range(stats.size()):
		var entry: Dictionary = stats[index]
		var attempts := int(entry["attempts"])
		result.append({
			"wave": index + 1,
			"attempts": attempts,
			"win_rate": float(entry["wins"]) / attempts if attempts > 0 else 0.0,
			"average_gold": float(entry["gold_total"]) / attempts if attempts > 0 else 0.0,
			"average_battle_seconds": float(entry["battle_seconds"]) / attempts if attempts > 0 else 0.0,
			"units_lost": int(entry["units_lost"]),
			"losses_per_battle": float(entry["units_lost"]) / attempts if attempts > 0 else 0.0,
			"average_loot": float(entry["loot_total"]) / attempts if attempts > 0 else 0.0,
			"legendary_drops": int(entry["legendary_total"]),
			"average_gray_sale_gold": float(entry["loot_gold_total"]) / attempts if attempts > 0 else 0.0,
			"average_army": float(entry.get("army_total", 0)) / attempts if attempts > 0 else 0.0
		})
	return result

func _print_summary(strategy: String, data: Dictionary) -> void:
	print("\n=== %s ===" % strategy)
	print("Побед в кампании: %.1f%% | средняя волна: %.2f | оценка длины: %.2f мин | победа: %.2f мин | в казну: %.1f" % [data["campaign_win_rate"] * 100, data["average_reached_wave"], data["average_estimated_minutes"], data["average_win_minutes"], data["average_deposited_gold"]])
	print("Распределение: %s" % JSON.stringify(data["reached_wave_distribution"]))
	for wave in data["waves"]:
		if int(wave["attempts"]) > 0:
			print("Волна %2d: побед %5.1f%% | золото %6.1f | армия %5.1f | бой %4.1f сек | потерь %.2f | лут %.2f | попыток %d" % [wave["wave"], wave["win_rate"] * 100, wave["average_gold"], wave["average_army"], wave["average_battle_seconds"], wave["losses_per_battle"], wave["average_loot"], wave["attempts"]])
	print("")

func _self_check() -> void:
	var initial_ribbon: Array = BalanceData.get_data()["run"]["starting_ribbon"]
	_check(initial_ribbon.size() == 15 and initial_ribbon.count("gold") == 2 and initial_ribbon.count("charge") == 2)
	_check(initial_ribbon.count("guardian") == 5 and initial_ribbon.count("archer") == 4 and initial_ribbon.count("healer") == 2)
	var expected_rewards := [24, 30, 36, 42, 60, 48, 54, 60, 66, 90, 72, 78, 84, 90, 150]
	_check(BalanceData.campaign_waves() == expected_rewards.size())
	for wave_index in range(expected_rewards.size()):
		_check(int(BalanceData.wave_data(wave_index + 1)["reward"]) == expected_rewards[wave_index])
		_check(BalanceData.is_boss_wave(wave_index + 1) == (wave_index + 1 in [5, 10, 15]))
	RunState.start_run(12345)
	_check(RunState.army_roster == ["guardian", "guardian", "archer", "healer"])
	var drum := preload("../src/systems/ribbon_system.gd").new()
	var before_gold: int = RunState.gold
	_check(not drum.spin())
	_check(RunState.choose_difficulty(0))
	RunState.ribbon = ["guardian"]
	_check(drum.spin() and drum.awarded.size() == 8)
	_check(_summons.resolve_lines(drum.awarded).units.size() == 8)
	for role in ["guardian", "archer", "healer"]:
		_check(_summons.reinforcement(role).units == [role], "Один боец за линию: " + role)
	_check(drum.spin(0) and drum.awarded.is_empty() and not drum.spin(1))
	_check(RunState.gold == before_gold and RunState.musters_left == 1)
	RunState.ribbon = ["charge"]
	_check(drum.spin() and not drum.spin())
	_check(_summons.resolve_lines(drum.awarded).units.size() == 8)
	_check(is_equal_approx(RunState.damage_bonus, 2.0) and RunState.musters_left == 0)
	RunState.start_run(1)
	var muster_costs: Array = BalanceData.get_data()["run"]["muster_costs"]
	_check(RunState.max_musters_per_wave() == 2, "Базово 2 призыва за волну")
	_check(RunState.next_muster_cost() == int(muster_costs[0]) and RunState.pay_muster())
	RunState.musters_left = 1
	var gold_before: int = RunState.gold
	_check(RunState.next_muster_cost() == int(muster_costs[1]) and RunState.pay_muster() and RunState.gold == gold_before - int(muster_costs[1]))
	RunState.extra_musters = 1
	RunState.musters_left = 1
	RunState.gold = int(muster_costs[2]) - 1
	_check(RunState.next_muster_cost() == int(muster_costs[2]) and not RunState.pay_muster() and RunState.gold == int(muster_costs[2]) - 1, "Третий призыв с улучшением стоит muster_costs[2]")
	RunState.extra_musters = 0
	RunState.start_run(1)
	RunState.start_run(3)
	RunState.gold = 5
	_check(RunState.should_end_run(false, 3) and not RunState.should_end_run(true, 0))
	RunState.start_run(4)
	RunState.gold = 759
	RunState.wave = 15
	RunState.won = false
	_check(RunState.max_spell_hand() == 3)
	_check(RunState.campaign_treasury_amount() == 291, "Поражение на 15-й: 20% золота + 10 за 14 волн")
	RunState.gold = 5000
	_check(RunState.campaign_treasury_amount() == 300, "Казна за поражение ограничена капом")
	RunState.gold = 60
	RunState.wave = 5
	_check(RunState.campaign_treasury_amount() == 52, "Поражение на 5-й: 12 + 40")
	RunState.won = true
	RunState.gold = 300
	_check(RunState.campaign_treasury_amount() == 300, "Победа зачисляет всё золото")
	RunState.won = false
	RunState.extra_defeat_treasury_ratio = 0.1
	RunState.gold = 100
	RunState.wave = 6
	_check(RunState.campaign_treasury_amount() == 80, "Страховка 1: 30% золота + 10 за волны")
	RunState.extra_defeat_treasury_ratio = 0.0
	RunState.meta_gold_line = 0.5
	var boosted_gold := _summons.reinforcement("gold")
	_check(boosted_gold["gold"] == 6, "Ювелир повышает доход золотой карты")
	RunState.meta_gold_line = 0.0
	RunState.start_run(777)
	RunState.retries_left = 1
	RunState.gold = 77
	RunState.army_roster = [{"id": "archer", "hp": 30.0, "level": 1, "experience": 0.0, "equipment": {}}]
	RunState.spell_hand = [{"uid": 1, "id": "rage"}]
	RunState.store_wave_snapshot()
	RunState.gold = 5
	RunState.army_roster = []
	RunState.spell_hand = []
	RunState.history.append({"wave": 1})
	RunState.finished = true
	_check(RunState.can_retry_wave(), "Второй шанс доступен после поражения")
	RunState.choose_difficulty(2)
	_check(RunState.retry_wave(), "Второй шанс переигрывает волну")
	_check(RunState.gold == 77 and RunState.army_roster.size() == 1 and RunState.spell_hand.size() == 1, "Второй шанс восстанавливает армию, золото и руку")
	_check(RunState.history.is_empty() and not RunState.finished, "Второй шанс откатывает запись волны")
	_check(RunState.difficulty == -1)
	_check(not RunState.can_retry_wave(), "Второй шанс тратится")
	RunState.start_run(12345)
	RunState.gold = 100
	var first_allies := _summons.create_allies(["guardian", "archer"])
	var second_allies := _summons.create_allies(["guardian", "archer"])
	var first_battle := BattleSystem.new().simulate(first_allies, _waves.create_enemies(1))
	var second_battle := BattleSystem.new().simulate(second_allies, _waves.create_enemies(1))
	_check(first_battle.victory == second_battle.victory)
	_check(is_equal_approx(first_battle.duration, second_battle.duration))
	var duel_allies := _summons.create_allies(["guardian"])
	var duel_enemies := [UnitInstance.new(UnitData.new("armored", "enemy"), Vector2(735, 170))]
	var duel := BattleSystem.new().simulate(duel_allies, duel_enemies)
	_check(duel.duration < float(BalanceData.get_data()["battle"]["max_seconds"]), "Орк-воин и Броневик должны сблизиться и завершить дуэль")
	_check(duel.log.filter(func(event: Dictionary) -> bool: return event["kind"] == "attack").size() >= 2)
	var leveled: UnitInstance = _summons.create_allies(["guardian"])[0]
	leveled.hp = 50
	var old_damage: float = leveled.data.damage
	_check(leveled.gain_experience(float(leveled.experience_required()) / float(BalanceData.get_data()["progression"]["xp_gain_multiplier"])) == 1)
	_check(leveled.level == 2 and leveled.hp == leveled.data.max_hp and leveled.data.damage > old_damage)
	var capped: UnitInstance = _summons.create_allies(["guardian"])[0]
	var max_ally_level := int(BalanceData.get_data()["progression"]["max_ally_level"])
	capped.set_progress(max_ally_level + 3, 0.0, capped.data.max_hp)
	_check(capped.level == max_ally_level, "Уровень союзника не должен превышать max_ally_level")
	_check(capped.gain_experience(100000.0) == 0 and capped.level == max_ally_level)
	var packed := _summons.create_allies(["guardian", "guardian"])
	packed[1].position = packed[0].position
	var separation_battle := BattleSystem.new()
	separation_battle.setup(packed, [UnitInstance.new(UnitData.new("swarmer", "enemy"), Vector2(850, 170))])
	separation_battle.step(0.1)
	_check(packed[0].position.distance_to(packed[1].position) >= float(BalanceData.get_data()["battle"]["collision_radius"]) * 2.0 - 0.25)
	_check(packed[0].attack_direction >= 0 and packed[0].attack_direction < 8)
	var base_enemies := _waves.create_enemies(1, 1)
	var scaled_enemies := _waves.create_enemies(5, 1)
	var late_enemies := _waves.create_enemies(9, 1)
	_check(base_enemies.size() == _wave_enemy_count(1) and scaled_enemies.size() == _wave_enemy_count(5) and late_enemies.size() == _wave_enemy_count(9))
	_check(base_enemies.all(func(unit: UnitInstance) -> bool: return unit.level == 1))
	_check(scaled_enemies.all(func(unit: UnitInstance) -> bool: return unit.level == _waves.enemy_level_for_wave(5)))
	_check(late_enemies.all(func(unit: UnitInstance) -> bool: return unit.level == _waves.enemy_level_for_wave(9)))
	var boss_one: UnitInstance = scaled_enemies.filter(func(unit: UnitInstance) -> bool: return unit.data.is_boss)[0]
	var boss_two: UnitInstance = _waves.create_enemies(10, 1).filter(func(unit: UnitInstance) -> bool: return unit.data.is_boss)[0]
	var final_boss: UnitInstance = _waves.create_enemies(15, 1).filter(func(unit: UnitInstance) -> bool: return unit.data.id == "orc_king")[0]
	_check(boss_one.data.id == "bruiser" and boss_two.data.id == "berserker" and final_boss.data.id == "orc_king")
	_check(boss_one.level == _waves.enemy_level_for_wave(5) and boss_two.level == _waves.enemy_level_for_wave(10) and final_boss.level == _waves.enemy_level_for_wave(15))
	var level_step := maxi(1, int(BalanceData.get_data()["campaign"]["enemy_level_step"]))
	var late_bonus := int(BalanceData.get_data()["campaign"].get("late_level_bonus", 0))
	_check(_waves.enemy_level_for_wave(13) == 1 + floori(12.0 / level_step) + late_bonus)
	_check(_waves.create_enemies(13, 1).all(func(unit: UnitInstance) -> bool: return unit.level == _waves.enemy_level_for_wave(13)))
	_check(final_boss.data.is_boss and BalanceData.is_final_wave(15))
	var ordered := _summons.create_allies(["guardian", "guardian", "archer", "archer", "archer", "healer"])
	_check(ordered[0].position.x > ordered[2].position.x and ordered[1].position.x > ordered[2].position.x)
	_check(ordered[5].position.x < ordered[0].position.x and ordered[5].position.x < ordered[1].position.x)
	_check(ordered[5].position.y > ordered[2].position.y and ordered[5].position.y < ordered[4].position.y)
	FormationSystem.new().apply_allies(ordered, "two_sides")
	var has_left: bool = ordered.any(func(unit: UnitInstance) -> bool: return unit.position.x < 450.0)
	var has_right: bool = ordered.any(func(unit: UnitInstance) -> bool: return unit.position.x > 450.0)
	_check(has_left and has_right)
	FormationSystem.new().apply_allies(ordered, "circle")
	_check(ordered[0].position.distance_to(Vector2(450, 170)) > ordered[2].position.distance_to(Vector2(450, 170)))
	var formation := _summons.create_allies(["guardian", "archer"])
	formation[1].position.x = formation[0].position.x + 10.0
	var formation_battle := BattleSystem.new()
	formation_battle.setup(formation, [UnitInstance.new(UnitData.new("swarmer", "enemy"), Vector2(850, 170))])
	for step_index in range(10):
		formation_battle.step(0.1)
	_check(formation[1].position.x <= formation[0].position.x - 25.0, "Орк-лучник должен держаться за орком-воином")
	var five_archers := _summons.create_allies(["archer", "archer", "archer", "archer", "archer"])
	for archer in five_archers:
		archer.set_progress(5, 0.0, archer.data.max_hp)
	var archer_battle := BattleSystem.new()
	archer_battle.record_events = false
	var archer_result := archer_battle.simulate(five_archers, _waves.create_enemies(10, 5))
	_check(not archer_result.victory, "Пять Стрелков 5-го уровня не должны побеждать боссов 5-го забега")
	var default_reward := BalanceData.wave_reward(1)
	BalanceData.write_value(["run", "reward_multiplier"], 2.0)
	_check(BalanceData.wave_reward(1) == default_reward * 2)
	BalanceData.write_value(["run", "muster_costs", 0], 7)
	_check(int(BalanceData.read_value(["run", "muster_costs", 0])) == 7)
	BalanceData.reset_to_defaults()
	_check(BalanceData.wave_reward(1) == default_reward and int(BalanceData.read_value(["run", "muster_costs", 0])) == 0)
	_section = "editor"
	_editor_self_check()
	_section = "loot"
	_loot_self_check()
	_section = "magic"
	_magic_self_check()
	_section = "screens"
	var run_screen = load("res://src/ui/run_screen.gd").new()
	RunState.start_run(1)
	run_screen._phase = "muster"
	_check(run_screen._can_edit_wave())
	RunState.musters_left -= 1
	_check(not run_screen._can_edit_wave())
	RunState.musters_left = RunState.max_musters_per_wave()
	_check(is_equal_approx(run_screen._battle_time_scale(), 1.0))
	run_screen._awaiting_spell_target = true
	_check(is_equal_approx(run_screen._battle_time_scale(), 0.25))
	run_screen._awaiting_spell_target = false
	_check(is_equal_approx(run_screen._battle_time_scale(), 1.0))
	run_screen.free()
	var balance_screen: Node = load("res://scenes/screens/balance_screen.tscn").instantiate()
	root.add_child(balance_screen)
	_check(balance_screen.get_child_count() > 0)
	var ribbon_editor: StartingRibbonEditor = balance_screen._starting_ribbon_editor
	var initial_ribbon_size := int(BalanceData.get_data()["run"]["starting_ribbon"].size())
	ribbon_editor._add_symbol("gold")
	_check(int(BalanceData.get_data()["run"]["starting_ribbon"].size()) == initial_ribbon_size + 1)
	ribbon_editor._remove_symbol(initial_ribbon_size)
	_check(int(BalanceData.get_data()["run"]["starting_ribbon"].size()) == initial_ribbon_size)
	balance_screen.queue_free()
	RunState.start_run(2)
	var wave_screen = load("res://scenes/screens/run_screen.tscn").instantiate()
	root.add_child(wave_screen)
	_check(wave_screen._menu_button.visible and not wave_screen._menu_button.disabled)
	wave_screen._ask_exit_to_menu()
	_check(wave_screen._phase == "exit_prompt" and wave_screen._exit_confirm.visible)
	wave_screen._cancel_exit_to_menu()
	_check(wave_screen._phase == "difficulty" and RunState.difficulty == -1)
	var initial_count: int = wave_screen._allies.size()
	var initial_gold: int = RunState.gold
	var base_hp: float = wave_screen._enemies[0].data.max_hp
	_check(wave_screen._fight_button.disabled and wave_screen._confirm_recruit.disabled)
	wave_screen._start_battle()
	wave_screen._spin()
	_check(wave_screen._phase == "difficulty" and wave_screen._allies.size() == initial_count)
	_check(not RunState.choose_difficulty(-1) and not RunState.choose_difficulty(3))
	for level in range(3):
		_check(RunState.wave_reward(1,level) == [24,48,72][level])
		_check(is_equal_approx(RunState.DIFFICULTIES[level].power, [1.0,1.4,1.8][level]))
	wave_screen._difficulty_buttons[1].pressed.emit()
	_check(RunState.gold == initial_gold and RunState.difficulty == 1)
	_check(RunState.victory_gold(true) == 48 and RunState.victory_gold(false) == 0)
	_check(wave_screen._enemies[0].data.max_hp == roundf(base_hp * RunState.enemy_power()))
	_check(wave_screen._difficulty_buttons[2].disabled and not wave_screen._fight_button.disabled)
	_check(wave_screen._redraw_buttons[0].disabled)
	wave_screen._confirm_recruit.pressed.emit()
	_check(wave_screen._spinning and wave_screen._fight_button.disabled)
	wave_screen._start_battle()
	wave_screen._spin()
	_check(wave_screen._phase == "muster" and RunState.musters_left == 1)
	while wave_screen._spinning:
		await process_frame
	_check(wave_screen._allies.size() >= initial_count and RunState.gold >= initial_gold)
	var first_grid: Array = wave_screen._ribbon.result.grid.duplicate()
	await wave_screen._spin(1)
	for index in [0,2,3,5,6,8]:
		_check(first_grid[index] == wave_screen._ribbon.result.grid[index])
	_check(wave_screen._redraw_buttons[0].disabled and RunState.musters_left == 1)
	await wave_screen._spin()
	_check(wave_screen._phase == "muster" and not wave_screen._battle_active)
	_check(wave_screen._confirm_recruit.disabled and not wave_screen._fight_button.disabled)
	wave_screen._fight_button.pressed.emit()
	_check(wave_screen._phase == "battle" and wave_screen._battle_active)
	_check(RunState.difficulty == 1 and is_equal_approx(wave_screen._battle.enemy_power, 1.4))
	_check(wave_screen._battle_active)
	wave_screen._ask_exit_to_menu()
	_check(wave_screen._phase == "exit_prompt" and not wave_screen._battle_active)
	wave_screen._cancel_exit_to_menu()
	_check(wave_screen._phase == "battle" and wave_screen._battle_active)
	wave_screen._battle_active = false
	wave_screen._audio.stop_effects()
	wave_screen.queue_free()
	RunState.advance_wave()
	_check(RunState.difficulty == -1 and RunState.victory_gold(true) == 0)
	_check(not JSON.stringify(RunState.serialize()).is_empty())
	_section = "last-redraw"
	RunState.start_run(9090)
	RunState.apply_meta({"upgrades": {"extra_muster": 1}})
	wave_screen = load("res://scenes/screens/run_screen.tscn").instantiate()
	root.add_child(wave_screen)
	wave_screen._select_difficulty(0)
	for spin in range(RunState.max_musters_per_wave()):
		await wave_screen._spin()
	_check(RunState.musters_left == 0 and wave_screen._phase == "muster")
	await wave_screen._spin(0)
	_check(wave_screen._phase == "muster" and not wave_screen._battle_active)
	_check(wave_screen._redraw_buttons[0].disabled and not wave_screen._fight_button.disabled)
	wave_screen._fight_button.pressed.emit()
	_check(wave_screen._phase == "battle" and wave_screen._battle_active)
	wave_screen._battle_active = false
	wave_screen._audio.stop_effects()
	wave_screen.queue_free()
	_section = "meta-flow"
	RunState.start_run(9090)
	RunState.apply_meta({"upgrades": {"barracks_guardian": 2, "barracks_archer": 3, "barracks_healer": 2, "barracks_lancer": 1, "war_chest": 3, "extra_muster": 1, "forge": 2, "guarantee": 2, "jeweler": 2, "mentor": 2, "insurance": 2, "second_chance": 1, "spell_slots": 2, "hospital": 1, "trophies": 2, "reliquary": 1, "appraiser": 2, "generous": 2, "column_redraw": 2}})
	_check(RunState.gold == 60 + 60)
	_check(RunState.extra_musters == 1 and RunState.max_musters_per_wave() == 3)
	_check(RunState.extra_spell_slots == 2 and RunState.max_spell_hand() == 5)
	_check(RunState.spawn_level_for("guardian") == 3 and RunState.spawn_level_for("archer") == 4, "Казармы рыцарей и стрелков дают разные уровни")
	_check(RunState.spawn_level_for("healer") == 3 and RunState.spawn_level_for("lancer") == 2, "У шаманов и наездников свои уровни")
	var roster_levels_ok := true
	for entry in RunState.army_roster:
		if int(entry.get("level", 1)) != RunState.spawn_level_for(str(entry["id"])):
			roster_levels_ok = false
	_check(roster_levels_ok, "Стартовый отряд получает уровень своей ветки")
	_check(RunState.muster_discount == 2, "Снабжение сохраняет купленные уровни")
	_check(is_equal_approx(RunState.meta_item_stats, 0.16), "Горнило Хаоса 2: +16% статов предметов")
	_check(is_equal_approx(RunState.meta_gold_line, 0.5), "Ювелир 2: +50% золота с карты")
	_check(is_equal_approx(RunState.meta_experience, 0.5), "Наставник 2: +50% опыта")
	_check(is_equal_approx(RunState.extra_defeat_treasury_ratio, 0.2), "Страховка 2: +20 п.п. к казне")
	_check(RunState.retries_left == 1, "Второй шанс даёт одну переигровку")
	_check(RunState.rarity_floor_level == 2, "Гарантия 2 активна")
	_check(_loot.apply_rarity_floor("gray", false) == "green", "Гарантия: серый дроп становится зелёным")
	_check(_loot.apply_rarity_floor("blue", true) == "purple", "Гарантия 2: дроп босса не ниже фиолетового")
	_check(_loot.apply_rarity_floor("blue", false) == "blue", "Гарантия не поднимает обычный синий дроп")
	_check(_loot.apply_rarity_floor("orange", true) == "orange", "Гарантия не понижает оранжевый")
	_check(RunState.revive_count() == 1, "Госпиталь возвращает одного бойца")
	_check(is_equal_approx(RunState.meta_elite_drop, 0.2), "Трофейщик 2: элита +20 п.п.")
	_check(is_equal_approx(RunState.meta_boss_extra, 0.3), "Трофейщик 2: босс +30 п.п.")
	_check(is_equal_approx(RunState.sale_multiplier(), 1.4), "Оценщик 2: продажа +40%")
	_check(is_equal_approx(RunState.meta_wave_reward, 0.2) and RunState.wave_reward(1) == 29, "Щедрые награды 2: 24 → 29")
	_check(RunState.wave_reward(1,1) == 58 and RunState.wave_reward(1,2) == 87, "Сначала округляется базовая награда с улучшениями")
	_check(RunState.backpack.size() == 1 and str(RunState.backpack[0].get("source", "")) == "Реликварий", "Реликварий кладёт реликвию в рюкзак")
	var revived_unit := UnitInstance.new(UnitData.new("archer", "ally"), Vector2.ZERO)
	revived_unit.hp = 0.0
	var survivor := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2.ZERO)
	RunState.wave = 3
	_loot.resolve_after_battle([revived_unit, survivor], [])
	_check(revived_unit.is_alive() and revived_unit.hp > 0.0, "Госпиталь поднимает павшего после боя")
	_check(int(RunState.loot_report.get("revived", 0)) == 1, "Госпиталь пишет возврат в отчёт")
	var spawned: UnitInstance = SummonSystem.new().create_allies(["archer"])[0]
	_check(spawned.level == 4, "Призванные стрелки получают уровень Казармы стрелков")
	var spawned_lancer: UnitInstance = SummonSystem.new().create_allies(["lancer"])[0]
	_check(spawned_lancer.level == 2, "Орки-наездники получают уровень Волчьего загона")
	var meta_save: ArmySaveSystem = GameState.meta_save
	var original_save_path := meta_save.save_path
	meta_save.save_path = "user://meta_flow_test.json"
	if FileAccess.file_exists(meta_save.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(meta_save.save_path))
	meta_save.deposit_to_treasury(300, false, 10)
	RunState.start_run(4242)
	RunState.wave = 15
	RunState.won = true
	RunState.finished = true
	RunState.campaign_deposited = true
	RunState.treasury_earned = 120
	RunState.history = [{"wave": 15, "victory": true, "reward_delta": 60, "duration": 42.0, "gold_after": 120}]
	var game_over: Node = load("res://scenes/screens/game_over_screen.tscn").instantiate()
	root.add_child(game_over)
	_check(game_over.get_child_count() > 0)
	game_over.queue_free()
	var meta_screen: Node = load("res://scenes/screens/meta_screen.tscn").instantiate()
	root.add_child(meta_screen)
	_check(meta_screen.get_child_count() > 0 and meta_screen._upgrades_list.get_child_count() == BalanceData.get_data()["meta"]["upgrades"].size())
	meta_screen._buy("war_chest")
	_check(meta_save.upgrade_level("war_chest") == 1 and meta_save.load_treasury() == 260)
	meta_screen.queue_free()
	meta_save.save_path = original_save_path
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://meta_flow_test.json"))
	_self_check_ok = _failures.is_empty()
	if not _failures.is_empty():
		for failure in _failures:
			printerr("  • %s" % failure)


func _editor_self_check() -> void:
	var original_swarmers := int(BalanceData.wave_data(1)["enemies"].get("swarmer", 0))
	for section in ["allies", "enemies"]:
		var units: Dictionary = BalanceData.get_data()[section]
		var ordered := UnitEditor.unit_ids_by_hp(units)
		_check(ordered.size() == units.size())
		for index in range(1, ordered.size()):
			_check(float(units[ordered[index - 1]]["hp"]) <= float(units[ordered[index]]["hp"]))
	_check(UnitArt.ASSET_PACK_02.size() == 20 and UnitArt.ASSET_ORDER.size() == 38, "В палитре должны быть 18 изображений первого набора и все 20 моделей второго")
	for art_id in UnitArt.ASSET_ORDER:
		var atlas := UnitArt.portrait(art_id) as AtlasTexture
		_check(atlas != null and atlas.atlas != null)
		_check(str(atlas.atlas.resource_path).begins_with("res://assets/tiny_rpg/"))
	for art_id in UnitArt.ASSET_PACK_02:
		_check(UnitArt.profile_for(art_id) == art_id and UnitArt.LABELS.has(art_id), "Нет профиля или названия модели: " + art_id)
		var frames := UnitAnimation._frames_for(art_id)
		for animation in ["idle", "walk", "attack_01", "attack_02", "hurt", "death"]:
			_check(frames.has_animation(animation) and frames.get_frame_count(animation) > 0, "%s: нет анимации %s" % [art_id, animation])
	var guardian: UnitInstance = _summons.create_allies(["guardian"])[0]
	var archer: UnitInstance = _summons.create_allies(["archer"])[0]
	var enemy_archer := UnitInstance.new(UnitData.new("enemy_archer", "enemy"), Vector2.ZERO)
	_assert_unit_preview(guardian, "chaos_warrior", "idle")
	_assert_unit_preview(archer, "chaos_bow", "idle")
	_assert_unit_preview(enemy_archer, "dawn_enemy_archer", "idle")
	var portrait := UnitArtButton.new()
	portrait.section = "allies"
	portrait.unit_id = "archer"
	portrait.art_id = "archer"
	root.add_child(portrait)
	_check(portrait._image.texture == UnitAnimation.preview_texture(archer))
	portrait.queue_free()
	BalanceData.get_data()["allies"]["guardian"]["texture"] = "bruiser"
	var reskinned: UnitInstance = _summons.create_allies(["guardian"])[0]
	_check(reskinned.data.texture_id == "bruiser" and UnitAnimation.profile_for(reskinned) == "soldier")
	BalanceData.reset_to_defaults()
	var unit_editor := UnitEditor.new()
	root.add_child(unit_editor)
	var unit_id := unit_editor.create_unit("allies")
	_check(BalanceData.get_data()["allies"].has(unit_id) and BalanceData.get_data()["symbols"].has(unit_id))
	unit_editor._assign_art("bruiser", "allies", unit_id)
	var created: UnitInstance = _summons.create_allies([unit_id])[0]
	_check(created.data.texture_id == "bruiser" and UnitAnimation.profile_for(created) == "soldier")
	unit_editor._swap_art({"section": "allies", "unit_id": unit_id}, {"section": "allies", "unit_id": "archer"})
	_check(BalanceData.read_value(["allies", unit_id, "texture"]) == "archer")
	_check(BalanceData.read_value(["allies", "archer", "texture"]) == "bruiser")
	unit_editor.queue_free()
	BalanceData.reset_to_defaults()
	var wave_editor := WaveEditor.new()
	wave_editor.wave = 1
	wave_editor.run_number = 1
	root.add_child(wave_editor)
	_check(wave_editor._rows.get_child_count() == BalanceData.get_data()["enemies"].size())
	wave_editor.queue_free()
	var original_path := BalanceData.save_path
	BalanceData.save_path = "user://editor_self_check.json"
	for revision in range(6):
		var previous := BalanceData.wave_snapshot(1)
		_check(BalanceData.save_wave_configuration(1, {"swarmer": revision + 4}, "Проверка %d" % revision, previous))
	_check(BalanceData.wave_history(1).size() == 5)
	_check(BalanceData.wave_history(1)[0]["comment"] == "Проверка 4")
	_check(BalanceData.restore_wave_configuration(1, 4))
	_check(int(BalanceData.wave_data(1)["enemies"]["swarmer"]) == 4)
	_check(BalanceData.wave_data(1)["comment"] == "Проверка 0")
	_check(BalanceData.wave_history(1).size() == 5)
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(BalanceData.save_path))
	_check(saved is Dictionary and int(saved["waves"][0]["enemies"]["swarmer"]) == 4)
	BalanceData.save_path = original_path
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://editor_self_check.json"))
	BalanceData.reload()
	_check(int(BalanceData.wave_data(1)["enemies"]["swarmer"]) == original_swarmers)
	_check(BalanceData.save_units_csv("user://units_self_check.csv"))
	var csv := FileAccess.get_file_as_string("user://units_self_check.csv")
	_check(csv.contains("side,id") and csv.contains("guardian") and csv.contains("swarmer"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://units_self_check.csv"))


func _assert_unit_preview(unit: UnitInstance, profile: String, file: String) -> void:
	_check(UnitAnimation.profile_for(unit) == profile)
	var atlas := UnitAnimation.preview_texture(unit) as AtlasTexture
	_check(atlas != null and atlas.atlas != null)
	_check(str(atlas.atlas.resource_path) == "res://assets/tiny_rpg/%s/%s.png" % [profile, file])


func _loot_self_check() -> void:
	_section = "loot-core"
	RunState.start_run(424242)
	RunState.normalize_army()
	_check(_loot.drop_count(0.0, 1.5) == 0)
	_check(_loot.drop_count(1.0, 0.0) == 1)
	_check(_loot.drop_count(1.0, 1.0) == 2)
	for roll_index in range(100):
		_check(_loot._roll_quality(false, 100.0) != "orange")
	var regular_enemies: Array = []
	for enemy_index in range(100):
		var enemy := UnitInstance.new(UnitData.new("swarmer", "enemy"), Vector2.ZERO)
		enemy.hp = 0.0
		regular_enemies.append(enemy)
	var default_drop_chance := float(BalanceData.read_value(["loot", "regular_drop_chance"]))
	BalanceData.write_value(["loot", "regular_drop_chance"], 1.0)
	var guaranteed_drops := _loot.generate_drops([regular_enemies[0]], {"quantity": 0.0, "quality": 1.0, "sale": 1.0}, 1, 1)
	_check(guaranteed_drops.size() == 1)
	BalanceData.write_value(["loot", "regular_drop_chance"], default_drop_chance)
	var regular_drops := _loot.generate_drops(regular_enemies, {"quantity": 0.0, "quality": 100.0, "sale": 1.0}, 1, 1)
	_check(not regular_drops.is_empty())
	_check(regular_drops.all(func(item: Dictionary) -> bool: return item["quality"] != "orange"))
	var elite := UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2.ZERO)
	elite.hp = 0.0
	var default_elite_chance := float(BalanceData.read_value(["loot", "elite_drop_chance"]))
	BalanceData.write_value(["loot", "elite_drop_chance"], 1.0)
	var elite_drops := _loot.generate_drops([elite], {"quantity": 0.0, "quality": 100.0, "sale": 1.0}, 9, 1)
	BalanceData.write_value(["loot", "elite_drop_chance"], default_elite_chance)
	_check(not elite_drops.is_empty(), "Элитный босс в обычной волне должен давать лут")
	_check(elite_drops.all(func(item: Dictionary) -> bool: return item["quality"] != "orange"), "Элитный босс не должен гарантировать оранжевый лут")
	var boss := UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2.ZERO)
	boss.hp = 0.0
	RunState.legendary_pity = int(BalanceData.get_data()["loot"]["pity_bosses"])
	var boss_drops := _loot.generate_drops([boss], {"quantity": 0.0, "quality": 1.0, "sale": 1.0}, 5, 1)
	_check(not boss_drops.is_empty())
	_check(boss_drops.all(func(item: Dictionary) -> bool: return item["quality"] in ["blue", "purple", "orange"]))
	_check(boss_drops.any(func(item: Dictionary) -> bool: return item["quality"] == "orange"))
	_check(boss_drops.all(func(item: Dictionary) -> bool: return item["quality"] in ["blue"] or not str(item.get("special", "")).is_empty()))
	_check(boss_drops.any(func(item: Dictionary) -> bool: return not str(item.get("special", "")).is_empty()))
	_check(RunState.legendary_pity == 0)
	RunState.relics_dropped = []
	var first_relics := _loot._create_relics_for_boss(5, 1.0, "Тестовый босс")
	var second_relics := _loot._create_relics_for_boss(10, 1.0, "Тестовый босс")
	var final_relics := _loot._create_relics_for_boss(15, 1.0, "Тестовый босс")
	_check(first_relics.size() == 2 and second_relics.size() == 2 and final_relics.size() == 1)
	_check(first_relics.all(func(item: Dictionary) -> bool: return item["quality"] == "purple"))
	_check(final_relics.all(func(item: Dictionary) -> bool: return item["quality"] == "orange"))
	_check(_loot._create_relics_for_boss(5, 1.0, "Тестовый босс").is_empty())
	var relic_specials: Array = []
	for item in first_relics + second_relics + final_relics:
		var relic := ItemInstance.new(item)
		_check(relic.is_relic() and not relic.special_id().is_empty())
		relic_specials.append(relic.special_id())
	_check(relic_specials.size() == 5)
	for template in BalanceData.get_data()["loot"]["relics"]:
		_check(relic_specials.has(str(template["special"])))
	RunState.relics_dropped = []
	_section = "loot-equip"
	RunState.next_item_uid = 10000
	var sword := _test_item(9001, "sword", "green", {"damage_pct": 0.2})
	RunState.backpack = [sword]
	_check(_inventory.equip(0, 9001)["success"])
	_check(RunState.backpack.is_empty())
	var guardian: UnitInstance = _summons.create_allies(RunState.army_roster)[0]
	var base_guardian: UnitInstance = _summons.create_allies(["guardian"])[0]
	_check(is_equal_approx(guardian.data.damage, base_guardian.data.damage * 1.2))
	_check(is_equal_approx(guardian.clone().data.damage, guardian.data.damage))
	var bow := _test_item(9002, "bow", "blue", {"damage_pct": 0.25})
	RunState.backpack.append(bow)
	_check(not _inventory.equip(0, 9002)["success"])
	_check(_inventory.equip(2, 9002)["success"])
	var axe := _test_item(9003, "axe", "blue", {"damage_pct": 0.3})
	RunState.backpack.append(axe)
	_check(_inventory.equip(0, 9003)["success"])
	_check(not _inventory.item_by_uid(9001).is_empty())
	_check(_inventory.item_by_uid(9003).is_empty())
	var gray_armor := _test_item(9004, "armor", "gray", {"hp_pct": 0.2, "armor": 0.1})
	RunState.backpack.append(gray_armor)
	_check(_inventory.equip(0, 9004)["success"])
	guardian = _summons.create_allies(RunState.army_roster)[0]
	_check(is_equal_approx(guardian.data.max_hp, roundf(base_guardian.data.max_hp * 1.2)))
	_check(is_equal_approx(guardian.data.armor, 0.1))
	var staff := _test_item(9005, "staff", "purple", {"healing_pct": 0.5, "damage_pct": 0.5})
	_check(not ItemInstance.new(staff).stats.has("damage_pct"))
	RunState.backpack.append(staff)
	_check(_inventory.equip(3, 9005)["success"])
	var healer: UnitInstance = _summons.create_allies([RunState.army_roster[3]])[0]
	_check(is_equal_approx(healer.data.heal_per_second, 12.0))
	_check(is_equal_approx(healer.data.damage, float(BalanceData.ally_data("healer")["damage"])))
	var sale_gray := _test_item(9010, "amulet", "gray", {})
	sale_gray["sale_coefficient"] = 1.5
	RunState.backpack.append(sale_gray)
	RunState.backpack.append(_test_item(9011, "amulet", "green", {}))
	RunState.backpack.append(_test_item(9012, "amulet", "orange", {}))
	var sale := _inventory.gray_sale()
	var gold_before: int = RunState.gold
	var sale_result := _inventory.sell_all_gray()
	_check(sale_result["success"] and RunState.gold == gold_before + int(sale["total"]))
	_check(_inventory.gray_sale()["count"] == 0)
	_check(not _inventory.equipped_item(0, "armor").is_empty())
	_check(not _inventory.item_by_uid(9011).is_empty() and not _inventory.item_by_uid(9012).is_empty())
	_section = "loot-recovery"
	var dead := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2.ZERO)
	dead.hp = 0.0
	dead.equipment = {
		"weapon": _test_item(9100, "sword", "orange", {}),
		"offhand": _test_item(9101, "shield", "blue", {}),
		"armor": _test_item(9102, "armor", "green", {}),
		"amulet": _test_item(9103, "amulet", "gray", {})
	}
	var recovery := _loot.recover_from_dead([dead])
	_check(recovery["recovered"].size() == 3 and recovery["lost"].size() == 1)
	_check(recovery["recovered"].any(func(item: Dictionary) -> bool: return item["uid"] == 9100))
	_check(recovery["lost"].all(func(item: Dictionary) -> bool: return item["quality"] != "orange"))
	_check(dead.equipment.is_empty())
	var second_dead := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2.ZERO)
	second_dead.hp = 0.0
	second_dead.equipment = {
		"weapon": _test_item(9110, "sword", "gray", {}),
		"offhand": _test_item(9111, "shield", "green", {}),
		"armor": _test_item(9112, "armor", "blue", {}),
		"amulet": _test_item(9113, "amulet", "purple", {})
	}
	recovery = _loot.recover_from_dead([second_dead])
	_check(recovery["recovered"].size() == 2 and recovery["lost"].size() == 2)
	var capped_roster := [{"id": "guardian", "equipment": {"amulet": _test_item(9200, "amulet", "orange", {"loot_quantity": 9.0, "loot_quality": 9.0, "sale_value": 9.0})}}]
	var capped := _loot.army_bonuses_from_roster(capped_roster)
	var caps: Dictionary = BalanceData.get_data()["loot"]["caps"]
	_check(is_equal_approx(float(capped["quantity"]), float(caps["quantity"])))
	_check(is_equal_approx(float(capped["quality"]), float(caps["quality"])))
	_check(is_equal_approx(float(capped["sale"]), float(caps["sale"])))
	var wounded := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2.ZERO)
	wounded.hp = 20.0
	RunState.backpack.clear()
	var healing_report := _loot.resolve_after_battle([wounded], [])
	_check(is_equal_approx(wounded.hp, wounded.data.max_hp))
	_check(int(healing_report["healed"]) == 1)
	_check(is_equal_approx(float(_army_save.snapshot([wounded])[0]["hp"]), wounded.data.max_hp))
	_section = "loot-special"
	_special_loot_self_check()
	_section = "loot-advanced"
	_advanced_specials_self_check()
	_section = "loot-save"
	_check_legendary_save()
	_section = "loot-screen"
	RunState.start_run(777)
	RunState.normalize_army()
	RunState.backpack = [_test_item(9300, "sword", "orange", {"damage_pct": 0.5})]
	RunState.pending_loot = [9300]
	RunState.loot_report = {"drops": RunState.backpack.duplicate(true), "recovered": [], "lost": [], "units": []}
	var loot_screen: Node = load("res://scenes/screens/loot_screen.tscn").instantiate()
	root.add_child(loot_screen)
	_check(loot_screen.get_child_count() > 0)
	loot_screen._select_item(9300)
	_check(loot_screen._selected_uid == 9300)
	_check(_inventory.equip(0, 9300)["success"])
	loot_screen._refresh()
	var buttons := loot_screen.find_children("*", "Button", true, false)
	var equipped_tooltips := buttons.filter(func(button: Button) -> bool: return button.tooltip_text.contains("Рассечение"))
	_check(not equipped_tooltips.is_empty())
	loot_screen.queue_free()

func _magic_self_check() -> void:
	RunState.start_run(8801)
	var magic := MagicSystem.new()
	_check(magic.offers.size() == 4)
	_check(magic.offers.filter(func(offer: Dictionary) -> bool: return MagicSystem.spell_data(offer["spell"])["type"] == "passive").size() == 2)
	_check(magic.offers.filter(func(offer: Dictionary) -> bool: return MagicSystem.spell_data(offer["spell"])["type"] == "instant").size() == 1)
	_check(magic.offers.filter(func(offer: Dictionary) -> bool: return MagicSystem.spell_data(offer["spell"])["type"] == "target").size() == 1)
	_check(not BalanceData.get_data()["spells"].has("unit_limit"))
	_check(not BalanceData.get_data()["spells"].has("card_counting"))
	_check(not BalanceData.get_data()["spells"].has("clone"))
	RunState.gold = 1000
	var gold_before: int = RunState.gold
	var purchase := magic.buy_offer(0)
	_check(purchase["success"] and RunState.spell_hand.size() == 1)
	_check(RunState.gold == gold_before - int(magic.offers[0]["price"]))
	_check(not magic.buy_offer(0)["success"])
	RunState.spell_hand = [{"uid": 1, "id": "xp_2"}, {"uid": 2, "id": "rage"}]
	magic.finish_wave()
	_check(RunState.spell_hand.size() == 1 and RunState.spell_hand[0]["id"] == "rage")
	RunState.spell_hand = [{"uid": 1, "id": "xp_2"}, {"uid": 2, "id": "rage"}, {"uid": 3, "id": "wall"}]
	_check(RunState.max_spell_hand() == 3, "Базовая рука: 3 карты")
	_check(not magic.buy_offer(1)["success"], "Базовая рука на 3 карты не принимает четвёртую")
	RunState.extra_spell_slots = 1
	_check(RunState.max_spell_hand() == 4, "Улучшение слота даёт четвёртую карту")
	_check(magic.buy_offer(1)["success"] and RunState.spell_hand.size() == 4, "Четвёртая карта покупается при 4 слотах")
	RunState.extra_spell_slots = 2
	RunState.spell_hand = [{"uid": 1, "id": "xp_2"}, {"uid": 2, "id": "rage"}, {"uid": 3, "id": "burst"}, {"uid": 4, "id": "wall"}, {"uid": 5, "id": "heal_area"}]
	_check(not magic.buy_offer(2)["success"], "Рука на 5 карт не принимает шестую")
	var lifecycle_battle := _spell_battle()
	_check(magic.use_spell(1, lifecycle_battle)["success"])
	_check(RunState.spell_hand.size() == 5 and RunState.spell_hand[1]["used"])
	_check(not magic.use_spell(1, lifecycle_battle)["success"])
	magic.finish_wave()
	_check(RunState.spell_hand.size() == 3)
	_check(RunState.spell_hand.all(func(entry: Dictionary) -> bool: return entry["id"] in ["burst", "wall", "heal_area"]))
	RunState.extra_spell_slots = 0
	RunState.spell_hand.clear()

	var experience_buff := _spell_battle()
	experience_buff.apply_passive(MagicSystem.spell_data("xp_2"))
	var experience_base := _spell_battle()
	experience_buff._grant_experience(100.0)
	experience_base._grant_experience(100.0)
	_check(is_equal_approx(experience_buff.allies[0].experience, experience_base.allies[0].experience * 2.0))
	var healing_buff := _spell_battle()
	healing_buff.apply_passive(MagicSystem.spell_data("healing_2"))
	healing_buff.allies[0].hp = 30.0
	_check(healing_buff._try_heal(healing_buff.allies[2]))
	_check(is_equal_approx(healing_buff.allies[0].hp, 46.0))
	var armor_buff := _spell_battle()
	armor_buff.apply_passive(MagicSystem.spell_data("armor_2"))
	_check(is_equal_approx(armor_buff._effective_armor(armor_buff.allies[0]), 0.16))
	var haste_buff := _spell_battle()
	haste_buff.apply_passive(MagicSystem.spell_data("haste_2"))
	_check(is_equal_approx(haste_buff._attack_rate(haste_buff.allies[0]), haste_buff.allies[0].data.attacks_per_second * 1.4))
	var critical_buff := _spell_battle()
	critical_buff.apply_passive(MagicSystem.spell_data("crit_3"))
	_check(is_equal_approx(float(critical_buff._spell_modifiers["crit_chance"]), 0.45))

	var summoned_battle := _spell_battle()
	_check(summoned_battle.cast_spell(MagicSystem.spell_data("summon_3"), Vector2.ZERO)["success"])
	_check(summoned_battle.allies.size() == 6 and summoned_battle.units.size() == 8)
	var lightning_battle := _spell_battle()
	var health_before := _total_health(lightning_battle.units)
	_check(lightning_battle.cast_spell(MagicSystem.spell_data("lightning"), Vector2.ZERO)["success"])
	_check(_total_health(lightning_battle.units) < health_before)
	var rage_battle := _spell_battle()
	var base_rate: float = rage_battle._attack_rate(rage_battle.allies[0])
	rage_battle.cast_spell(MagicSystem.spell_data("rage"), Vector2.ZERO)
	_check(rage_battle._attack_rate(rage_battle.allies[0]) > base_rate)
	_check(rage_battle._movement_rate(rage_battle.allies[0]) > rage_battle.allies[0].data.speed)
	var revive_battle := _spell_battle()
	revive_battle.allies[0].hp = 0.0
	_check(revive_battle.cast_spell(MagicSystem.spell_data("revive_1"), Vector2.ZERO)["success"])
	_check(revive_battle.allies[0].is_alive())
	var empty_revive := _spell_battle()
	_check(not empty_revive.cast_spell(MagicSystem.spell_data("revive_1"), Vector2.ZERO)["success"])
	var polymorph_battle := _spell_battle()
	var original_data: UnitData = polymorph_battle.enemies[0].data
	polymorph_battle.cast_spell(MagicSystem.spell_data("polymorph"), Vector2.ZERO)
	_check(polymorph_battle.enemies[0].data.id == "swarmer")
	polymorph_battle._process_spell_effects(5.1)
	_check(polymorph_battle.enemies[0].data == original_data)
	var boss := UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(700, 170))
	var boss_battle := BattleSystem.new()
	boss_battle.setup(_summons.create_allies(["guardian"]), [boss])
	var boss_data: UnitData = boss.data
	var boss_hp_ratio := boss.health_ratio()
	boss_battle.cast_spell(MagicSystem.spell_data("polymorph"), Vector2.ZERO)
	_check(boss.data.id == "bruiser" and boss.data.is_boss)
	_check(is_equal_approx(boss.data.damage, boss_data.damage * 0.7))
	_check(is_equal_approx(boss.data.max_hp, roundf(boss_data.max_hp * 0.7)))
	_check(is_equal_approx(boss.data.attacks_per_second, boss_data.attacks_per_second * 0.7))
	_check(is_equal_approx(boss.data.speed, boss_data.speed * 0.7))
	_check(is_equal_approx(float(boss.data.raw["aoe_damage"]), float(boss_data.raw["aoe_damage"]) * 0.7))
	_check(is_equal_approx(boss.health_ratio(), boss_hp_ratio))
	boss_battle._process_spell_effects(5.1)
	_check(boss.data == boss_data and is_equal_approx(boss.data.damage, boss_data.damage))
	var freeze_battle := _spell_battle()
	freeze_battle.cast_spell(MagicSystem.spell_data("freeze_all"), Vector2.ZERO)
	_check(freeze_battle.enemies.all(func(unit: UnitInstance) -> bool: return unit.stun_remaining >= 3.0))
	var shuffle_battle := _spell_battle()
	shuffle_battle.cast_spell(MagicSystem.spell_data("shuffle"), Vector2.ZERO)
	_check(shuffle_battle.enemies.all(func(unit: UnitInstance) -> bool: return unit.position.x >= 500.0 and unit.stun_remaining > 0.0))

	var burst_battle := _spell_battle()
	burst_battle.allies[0].position = Vector2(450, 170)
	burst_battle.enemies[0].position = Vector2(450, 170)
	var ally_hp: float = burst_battle.allies[0].hp
	var enemy_hp: float = burst_battle.enemies[0].hp
	burst_battle.cast_spell(MagicSystem.spell_data("burst"), Vector2(450, 170))
	_check(burst_battle.allies[0].hp < ally_hp and burst_battle.enemies[0].hp < enemy_hp)
	var heal_battle := _spell_battle()
	heal_battle.allies[0].position = Vector2(450, 170)
	heal_battle.enemies[0].position = Vector2(450, 170)
	heal_battle.allies[0].hp = 20.0
	heal_battle.enemies[0].hp = 5.0
	heal_battle.cast_spell(MagicSystem.spell_data("heal_area"), Vector2(450, 170))
	_check(heal_battle.allies[0].hp == 75.0 and heal_battle.enemies[0].hp == 60.0)
	var fire_battle := _spell_battle()
	fire_battle.allies[0].position = Vector2(450, 170)
	fire_battle.enemies[0].position = Vector2(450, 170)
	fire_battle.cast_spell(MagicSystem.spell_data("fire_wall"), Vector2(450, 170))
	health_before = _total_health(fire_battle.units)
	fire_battle._process_spell_effects(0.5)
	_check(_total_health(fire_battle.units) < health_before)
	var wall_battle := _spell_battle()
	var walker: UnitInstance = wall_battle.allies[0]
	walker.position = Vector2(350, 170)
	wall_battle.cast_spell(MagicSystem.spell_data("wall"), Vector2(450, 170))
	for step_index in range(200):
		wall_battle._move_unit(walker, Vector2(600, 170), 4.0)
	_check(walker.position.x > 500.0 and absf(walker.position.y - 170.0) > 1.0)
	var meteor_battle := _spell_battle()
	meteor_battle.cast_spell(MagicSystem.spell_data("meteor"), Vector2(450, 170))
	meteor_battle._process_spell_effects(1.1)
	_check(meteor_battle._delayed_spells.is_empty())
	_check(meteor_battle._zones.any(func(zone: Dictionary) -> bool: return zone["kind"] == "fire"))
	var gravity_battle := _spell_battle()
	var pulled: UnitInstance = gravity_battle.enemies[0]
	pulled.position = Vector2(550, 170)
	gravity_battle.cast_spell(MagicSystem.spell_data("gravity"), Vector2(450, 170))
	var distance_before: float = pulled.position.distance_to(Vector2(450, 170))
	gravity_battle._process_spell_effects(0.5)
	_check(pulled.position.distance_to(Vector2(450, 170)) < distance_before)
	var poison_battle := _spell_battle()
	poison_battle.enemies[0].position = Vector2(450, 170)
	poison_battle.cast_spell(MagicSystem.spell_data("poison"), Vector2(450, 170))
	_check(poison_battle._effective_armor(poison_battle.enemies[0]) < poison_battle.enemies[0].data.armor)
	var dome_battle := _spell_battle()
	var protected: UnitInstance = dome_battle.allies[0]
	protected.position = Vector2(450, 170)
	dome_battle.cast_spell(MagicSystem.spell_data("dome"), Vector2(450, 170))
	var dealt: float = dome_battle._apply_damage(protected, 100.0)
	_check(is_equal_approx(dealt, 55.0))
	var ice_battle := _spell_battle()
	ice_battle.enemies[0].position = Vector2(450, 170)
	ice_battle.cast_spell(MagicSystem.spell_data("ice"), Vector2(450, 170))
	ice_battle._process_spell_effects(0.1)
	_check(ice_battle.enemies[0].stun_remaining > 0.0)

	RunState.start_run(8802)
	RunState.army_roster[0] = "lancer"
	RunState.spell_hand = [{"uid": 1, "id": "xp_2"}, {"uid": 2, "id": "rage"}, {"uid": 3, "id": "burst"}]
	var run_screen: Node = load("res://scenes/screens/run_screen.tscn").instantiate()
	root.add_child(run_screen)
	_check(run_screen._spell_hand._cards.size() == 5 and run_screen._spell_hand._cards[3].disabled and run_screen._spell_hand._cards[4].disabled)
	run_screen._select_difficulty(0)
	run_screen._start_battle()
	_check(run_screen._battle_active)
	_check(is_equal_approx(float(run_screen._battle._spell_modifiers["experience"]), 2.0))
	var revived_ally: UnitInstance = run_screen._allies[0]
	_check(revived_ally.data.display_name == "Орк-наездник")
	RunState.spell_hand[1] = {"uid": 2, "id": "revive_1"}
	EventBus.spells_changed.emit()
	var cards: Array = run_screen._spell_hand._cards
	_check(cards[0].passive_badge.visible and cards[0].mouse_filter == Control.MOUSE_FILTER_IGNORE)
	_check(cards[1].disabled and not cards[1].passive_badge.visible)
	run_screen._spell_hand._cards[1].pressed.emit()
	_check(not RunState.spell_hand[1].get("used", false))
	revived_ally.burn_remaining = 2.0
	revived_ally.burn_dps = 9999.0
	revived_ally.sunder_stacks = 2
	run_screen._battle._apply_damage(revived_ally, 99999.0)
	run_screen._flush_battle_events()
	run_screen._field.sync_units()
	_check(not cards[1].disabled and cards[1].mouse_filter == Control.MOUSE_FILTER_STOP)
	var revived_view: Node = run_screen._field._views[revived_ally.uid]
	revived_view._on_animation_finished()
	_check(revived_view._death_finished and not revived_view.should_be_visible())
	run_screen._spell_hand._cards[1].pressed.emit()
	_check(RunState.spell_hand[1].get("used", false))
	_check(cards[1].disabled and cards[1].mouse_filter == Control.MOUSE_FILTER_IGNORE)
	RunState.spell_hand[1] = {"uid": 2, "id": "revive_2"}
	EventBus.spells_changed.emit()
	_check(cards[1].disabled)
	_check(is_equal_approx(revived_ally.hp, revived_ally.data.max_hp * 0.4))
	_check(revived_ally.burn_remaining == 0 and revived_ally.sunder_stacks == 0)
	_check(run_screen._field._spell_bursts.back().position == revived_ally.position)
	_check(run_screen._events.back().contains("Орк-наездник"))
	RunState.spell_hand[1] = {"uid": 2, "id": "rage"}
	EventBus.spells_changed.emit()
	_check(revived_ally.is_alive() and revived_view.visible)
	_check(not revived_view._dying and not revived_view._death_finished)
	_check(revived_view._sprite.animation == "idle")
	_check(run_screen._spell_hand._cards[0].spell_id == "xp_2" and run_screen._spell_hand._cards[0].text.contains("АВТО"))
	run_screen._on_spell_requested(1)
	_check(RunState.spell_hand.size() == 3 and RunState.spell_hand[1]["used"])
	_check(run_screen._spell_hand._cards[1].text.contains("ИСПОЛЬЗОВАНА") and run_screen._spell_hand._cards[1].disabled)
	run_screen._on_spell_requested(2)
	_check(not run_screen._awaiting_spell_target and is_equal_approx(run_screen._battle_time_scale(), 1.0), "Нажатие на полевую карту не должно замедлять бой")
	var drag_card: SpellCard = run_screen._spell_hand._cards[2]
	drag_card._begin_spell_drag()
	_check(drag_card._drag_active and run_screen._awaiting_spell_target)
	_check(is_equal_approx(run_screen._battle_time_scale(), 0.25), "Перетаскивание должно замедлять бой")
	drag_card._notification(Control.NOTIFICATION_DRAG_END)
	_check(not run_screen._awaiting_spell_target and is_equal_approx(run_screen._battle_time_scale(), 1.0), "Отмена перетаскивания должна восстанавливать скорость")
	drag_card._begin_spell_drag()
	_check(run_screen._awaiting_spell_target)
	_check(run_screen._field._can_drop_data(Vector2.ZERO, {"type": "spell", "hand_index": 2}))
	run_screen._on_spell_dropped(2, Vector2(450, 170))
	_check(not run_screen._awaiting_spell_target and is_equal_approx(run_screen._battle_time_scale(), 1.0))
	_check(RunState.spell_hand.size() == 3 and RunState.spell_hand[2]["used"])
	run_screen._magic.finish_wave()
	_check(RunState.spell_hand.is_empty())
	run_screen._audio.stop_effects()
	run_screen.queue_free()
	RunState.start_run(8803)
	RunState.gold = 1000
	var shop_screen: Node = load("res://scenes/screens/shop_screen.tscn").instantiate()
	root.add_child(shop_screen)
	_check(shop_screen._spell_offers_row.get_child_count() == 4)
	_check(shop_screen._hand_row.get_child_count() == RunState.max_spell_hand())
	shop_screen._buy_spell(0)
	_check(RunState.spell_hand.size() == 1)
	_check(MagicSystem.spell_data(str(RunState.spell_hand[0]["id"]))["type"] == "passive")
	shop_screen._buy_spell(2)
	_check(RunState.spell_hand.size() == 2)
	var gold_before_discard: int = RunState.gold
	shop_screen._discard_spell(1)
	_check(RunState.spell_hand.size() == 1 and RunState.gold == gold_before_discard)
	_check(MagicSystem.spell_data(str(RunState.spell_hand[0]["id"]))["type"] == "passive")
	var wave_before: int = RunState.wave
	RunState.advance_wave()
	_check(RunState.wave == wave_before + 1 and RunState.spell_hand.size() == 1, "Купленный пассив должен сохраниться при переходе из магазина в волну")
	shop_screen.queue_free()
	RunState.start_run(8804)

func _spell_battle() -> BattleSystem:
	var allies := _summons.create_allies(["guardian", "archer", "healer"])
	var enemies: Array = [UnitInstance.new(UnitData.new("armored", "enemy"), Vector2(700, 120)), UnitInstance.new(UnitData.new("swarmer", "enemy"), Vector2(720, 220))]
	var battle := BattleSystem.new()
	battle.setup(allies, enemies)
	return battle

func _total_health(source: Array) -> float:
	var total := 0.0
	for unit in source:
		total += maxf(0.0, unit.hp)
	return total

func _check_legendary_save() -> void:
	var save := ArmySaveSystem.new()
	save.save_path = "user://meta_contract_test.json"
	if FileAccess.file_exists(save.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save.save_path))
	var legendary := _test_item(9250, "sword", "orange", {})
	var ordinary := _test_item(9251, "armor", "blue", {})
	var stored_gray := _test_item(9252, "amulet", "gray", {})
	var stored_legendary := _test_item(9253, "amulet", "orange", {})
	var roster := [{"id": "guardian", "hp": 100.0, "level": 1, "experience": 0.0, "equipment": {"weapon": legendary, "armor": ordinary}}]
	save.save_roster(roster, 3, [stored_gray, stored_legendary], 20, 2)
	var deposited := save.deposit_to_treasury(120, true, 15)
	_check(int(deposited["treasury"]) == 120 and int(deposited["campaigns"]) == 1 and int(deposited["wins"]) == 1)
	save.save_roster(roster, 3, [stored_gray, stored_legendary], 20, 2)
	_check(save.load_meta()["treasury"] == 120, "Сохранение ростера не должно затирать казну")
	var purchase := save.buy_upgrade("war_chest")
	_check(purchase["success"] and save.load_treasury() == 80)
	_check(save.upgrade_level("war_chest") == 1)
	_check(not save.buy_upgrade("war_chest")["success"] or save.load_treasury() == 50)
	save.reset_progress()
	_check(save.load_army().is_empty())
	_check(save.load_backpack().is_empty())
	var meta := save.load_meta()
	_check(meta["treasury"] == 80 and int(meta["upgrades"]["war_chest"]) == 1)
	_check(meta["campaigns"] == 1 and meta["wins"] == 1 and meta["best_wave"] == 15)
	_check(save.load_next_item_uid() == 20)
	save.save_roster(roster, 3, [stored_gray, stored_legendary], 20, 2)
	_check(save.reset_backpack())
	_check(save.load_backpack().is_empty())
	var preserved_army := save.load_army()
	_check(preserved_army.size() == 1)
	_check(int(preserved_army[0]["equipment"]["weapon"]["uid"]) == 9250)
	_check(int(preserved_army[0]["equipment"]["armor"]["uid"]) == 9251)
	_check(save.load_treasury() == 80 and save.upgrade_level("war_chest") == 1)
	save.deposit_to_treasury(50, false, 7)
	meta = save.load_meta()
	_check(meta["treasury"] == 130 and meta["campaigns"] == 2 and meta["wins"] == 1 and meta["best_wave"] == 15)
	_check(save.reset_meta())
	meta = save.load_meta()
	_check(meta["treasury"] == 0 and meta["campaigns"] == 0 and meta["wins"] == 0 and meta["best_wave"] == 0 and meta["total_deposited"] == 0)
	_check(int(meta["upgrades"]["war_chest"]) == 0)
	_check(save.load_army().is_empty() and save.load_backpack().is_empty())
	_check(int(save._read_data()["version"]) == ArmySaveSystem.SAVE_VERSION)
	var legacy_save := {"bank": 150, "total_banked": 500, "upgrades": {"extra_spin": 1, "reroll": 2}}
	save._migrate_legacy_data(legacy_save)
	_check(legacy_save["treasury"] == 150 and legacy_save["total_deposited"] == 500 and int(legacy_save["upgrades"]["extra_muster"]) == 1 and int(legacy_save["upgrades"]["column_redraw"]) == 2 and not legacy_save.has("bank") and not legacy_save["upgrades"].has("reroll"), "Миграция старого сейва переносит казну и id улучшений")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save.save_path))

func _test_item(uid: int, type_id: String, quality: String, stats: Dictionary) -> Dictionary:
	return ItemInstance.new({"uid": uid, "type_id": type_id, "quality": quality, "item_level": 1, "stats": stats}).to_dict()

func _wave_enemy_count(wave: int) -> int:
	var total := 0
	for count in BalanceData.wave_data(wave)["enemies"].values():
		total += maxi(0, int(count))
	return total


func _show_magic_preview() -> void:
	RunState.start_run(2026)
	RunState.spell_hand = [{"uid": 1, "id": "xp_2"}, {"uid": 2, "id": "rage"}, {"uid": 3, "id": "wall"}, {"uid": 4, "id": "meteor"}, {"uid": 5, "id": "heal_area"}]
	var run_screen: Node = load("res://scenes/screens/run_screen.tscn").instantiate()
	root.add_child(run_screen)
	run_screen._select_difficulty(0)
	run_screen._start_battle()
	run_screen._on_spell_requested(1)
	run_screen._on_spell_dropped(2, Vector2(465, 170))
	run_screen._on_spell_dropped(3, Vector2(590, 165))
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tools/magic_battle_preview.png")
	run_screen.queue_free()
	await process_frame
	RunState.start_run(2027)
	RunState.wave = 2
	RunState.gold = 200
	RunState.spell_hand = [{"uid": 1, "id": "xp_2", "used": false}, {"uid": 2, "id": "rage", "used": false}, {"uid": 3, "id": "wall", "used": false}]
	var shop_screen: Node = load("res://scenes/screens/shop_screen.tscn").instantiate()
	root.add_child(shop_screen)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tools/magic_shop_preview.png")
	print("Скриншоты магии сохранены")
	quit()

func _show_loot_preview() -> void:
	RunState.start_run(2026)
	RunState.run_number = 2
	RunState.wave = 5
	RunState.gold = 123
	RunState.normalize_army()
	var legendary := _test_item(9400, "sword", "orange", {"damage_pct": 0.32, "attack_speed_pct": 0.12, "hp_pct": 0.1})
	var bow := _test_item(9401, "bow", "purple", {"damage_pct": 0.24, "attack_speed_pct": 0.15})
	var armor := _test_item(9402, "armor", "blue", {"hp_pct": 0.2, "armor": 0.06})
	var amulet := _test_item(9403, "amulet", "green", {"loot_quantity": 0.1, "loot_quality": 0.06})
	var shield := _test_item(9404, "shield", "gray", {"hp_pct": 0.08, "armor": 0.04})
	RunState.backpack = [legendary, bow, armor, amulet, shield]
	RunState.pending_loot = [9400, 9401, 9402]
	RunState.loot_report = {"drops": [legendary, bow, armor], "recovered": [shield], "lost": [], "units": []}
	var screen: Node = load("res://scenes/screens/loot_screen.tscn").instantiate()
	root.add_child(screen)
	screen._select_item(9400)
	screen._ask_sell_gray()
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var error := image.save_png("res://tools/loot_preview.png")
	print("Скриншот рюкзака: res://tools/loot_preview.png" if error == OK else "Не удалось сохранить скриншот")
	quit()


func _special_loot_self_check() -> void:
	RunState.start_run(999)
	RunState.run_number = 1
	_check(ItemInstance.new(_test_item(9500, "sword", "blue", {})).special_id().is_empty())
	_check(ItemInstance.new(_test_item(9501, "sword", "purple", {})).special_id() == "cleave")
	_check(ItemInstance.new(_test_item(9502, "staff", "orange", {})).special_id() == "double_heal")
	var healer := UnitInstance.new(UnitData.new("healer", "ally"), Vector2(100, 100))
	healer.set_equipment({"weapon": _test_item(9503, "staff", "purple", {"healing_pct": 0.5})})
	var wounded_guardian := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2(150, 100))
	var wounded_archer := UnitInstance.new(UnitData.new("archer", "ally"), Vector2(100, 150))
	wounded_guardian.hp = 50.0
	wounded_archer.hp = 10.0
	var healing_battle := BattleSystem.new()
	healing_battle.setup([healer, wounded_guardian, wounded_archer], [UnitInstance.new(UnitData.new("swarmer", "enemy"), Vector2(700, 100))])
	_check(healing_battle._try_heal(healer))
	_check(wounded_guardian.hp > 50.0 and wounded_archer.hp > 10.0)
	var swordsman := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2(300, 100))
	swordsman.set_equipment({"weapon": _test_item(9504, "sword", "purple", {})})
	var first_target := UnitInstance.new(UnitData.new("armored", "enemy"), Vector2(340, 100))
	var cleave_target := UnitInstance.new(UnitData.new("armored", "enemy"), Vector2(370, 100))
	var cleave_battle := BattleSystem.new()
	cleave_battle.setup([swordsman], [first_target, cleave_target])
	cleave_battle._try_attack(swordsman, first_target)
	_check(cleave_target.hp < cleave_target.data.max_hp)
	var mace_guardian := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2(300, 100))
	mace_guardian.set_equipment({"weapon": _test_item(9505, "mace", "purple", {})})
	mace_guardian.attacks_made = 3
	var stunned_target := UnitInstance.new(UnitData.new("swarmer", "enemy"), Vector2(340, 100))
	var stun_battle := BattleSystem.new()
	stun_battle.setup([mace_guardian], [stunned_target])
	stun_battle._try_attack(mace_guardian, stunned_target)
	_check(stunned_target.stun_remaining > 0.0)
	stun_battle.step(0.1)
	_check(is_equal_approx(stunned_target.cooldown, 0.0))
	var visible_guardian := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2(300, 100))
	var hidden_archer := UnitInstance.new(UnitData.new("archer", "ally"), Vector2(100, 100))
	hidden_archer.set_equipment({"amulet": _test_item(9506, "amulet", "purple", {})})
	var attacker := UnitInstance.new(UnitData.new("swarmer", "enemy"), Vector2(700, 100))
	var hidden_battle := BattleSystem.new()
	hidden_battle.setup([visible_guardian, hidden_archer], [attacker])
	_check(hidden_battle._select_target(attacker, hidden_battle.allies) == visible_guardian)
	visible_guardian.hp = 0.0
	_check(hidden_battle._select_target(attacker, hidden_battle._alive(hidden_battle.allies)) == hidden_archer)
	var first_run_unit := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2.ZERO)
	var second_run_unit := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2.ZERO)
	var experience_battle := BattleSystem.new()
	RunState.run_number = 1
	experience_battle.allies = [first_run_unit]
	experience_battle._grant_experience(100.0)
	RunState.run_number = 2
	experience_battle.allies = [second_run_unit]
	experience_battle._grant_experience(100.0)
	_check(is_equal_approx(second_run_unit.experience, first_run_unit.experience), "Кампания не должна штрафовать опыт по номеру забега")


func _special_unit(unit_id: String, type_id: String, special_id: String, at: Vector2) -> UnitInstance:
	var item := _test_item(9600, type_id, "purple", {})
	item["special"] = special_id
	var unit := UnitInstance.new(UnitData.new(unit_id, "ally"), at)
	unit.set_equipment({ItemInstance.new(item).slot(): item})
	return unit

func _advanced_specials_self_check() -> void:
	_guardian_specials_self_check()
	_archer_specials_self_check()
	_healer_specials_self_check()
	_universal_specials_self_check()
	_relic_specials_self_check()

func _relic_specials_self_check() -> void:
	var base_guardian := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2(300, 100))
	var bulwark := _special_unit("guardian", "shield", "bulwark", Vector2(300, 100))
	var near_enemy := UnitInstance.new(UnitData.new("swarmer", "enemy"), Vector2(340, 100))
	var far_enemy := UnitInstance.new(UnitData.new("swarmer", "enemy"), Vector2(1000, 100))
	var battle := BattleSystem.new()
	battle.setup([bulwark], [near_enemy, far_enemy])
	_check(bulwark.data.armor > base_guardian.data.armor + 0.14)
	_check(near_enemy.taunted_uid == bulwark.uid and far_enemy.taunted_uid == 0)
	var breaker := _special_unit("guardian", "axe", "armor_breaker", Vector2(300, 100))
	var armored := UnitInstance.new(UnitData.new("armored", "enemy"), Vector2(340, 100))
	battle = BattleSystem.new()
	battle.setup([breaker], [armored])
	var full_armor := battle._damage_armor(armored, 0)
	var pierced_armor := battle._damage_armor(armored, breaker.uid)
	_check(full_armor > 0.0 and pierced_armor < full_armor and is_equal_approx(pierced_armor, full_armor * 0.5))
	var giant_slayer := _special_unit("guardian", "sword", "giant_slayer", Vector2(300, 100))
	var plain_swordsman := _special_unit("guardian", "sword", "", Vector2(300, 100))
	_check(not plain_swordsman.has_special("giant_slayer"))
	var boss_one := UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(340, 100))
	var boss_two := UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(340, 100))
	battle = BattleSystem.new()
	battle.setup([giant_slayer], [boss_one])
	battle._try_attack(giant_slayer, boss_one)
	battle = BattleSystem.new()
	battle.setup([plain_swordsman], [boss_two])
	battle._try_attack(plain_swordsman, boss_two)
	var giant_damage := boss_one.data.max_hp - boss_one.hp
	var plain_damage := boss_two.data.max_hp - boss_two.hp
	_check(giant_damage > plain_damage * 1.35)
	var hunter := _special_unit("archer", "bow", "backline_hunter", Vector2(100, 100))
	var front_enemy := UnitInstance.new(UnitData.new("swarmer", "enemy"), Vector2(200, 100))
	var back_enemy := UnitInstance.new(UnitData.new("enemy_archer", "enemy"), Vector2(400, 100))
	battle = BattleSystem.new()
	battle.setup([hunter], [front_enemy, back_enemy])
	_check(battle._select_target(hunter, battle.enemies) == back_enemy)
	var chain := _special_unit("archer", "crossbow", "chain", Vector2(100, 100))
	chain.attacks_made = 2
	var chain_targets: Array = []
	for x in [340.0, 370.0, 400.0]:
		chain_targets.append(UnitInstance.new(UnitData.new("swarmer", "enemy"), Vector2(x, 100)))
	battle = BattleSystem.new()
	battle.setup([chain], chain_targets)
	battle._try_attack(chain, chain_targets[0])
	_check(chain_targets[1].hp < chain_targets[1].data.max_hp and chain_targets[2].hp < chain_targets[2].data.max_hp)
	var ward := _special_unit("guardian", "armor", "ward", Vector2(300, 100))
	var attacker := UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(340, 100))
	battle = BattleSystem.new()
	battle.setup([ward], [attacker])
	var direct_hit := battle._apply_damage(ward, 100.0, attacker.uid, true)
	ward.hp = ward.data.max_hp
	var splash_hit := battle._apply_damage(ward, 100.0, attacker.uid, false)
	_check(direct_hit > 0.0 and is_equal_approx(splash_hit, direct_hit * 0.7))

func _guardian_specials_self_check() -> void:
	var thorn := _special_unit("guardian", "sword", "retribution", Vector2(300, 100))
	var melee_enemy := UnitInstance.new(UnitData.new("swarmer", "enemy"), Vector2(335, 100))
	var battle := BattleSystem.new()
	battle.setup([thorn], [melee_enemy])
	battle._try_attack(melee_enemy, thorn)
	_check(melee_enemy.hp < melee_enemy.data.max_hp)
	var taunter := _special_unit("guardian", "shield", "taunt", Vector2(300, 100))
	var archer := UnitInstance.new(UnitData.new("archer", "ally"), Vector2(100, 100))
	melee_enemy = UnitInstance.new(UnitData.new("swarmer", "enemy"), Vector2(350, 100))
	battle = BattleSystem.new()
	battle.setup([taunter, archer], [melee_enemy])
	battle._process_ally_special(taunter)
	_check(melee_enemy.taunted_uid == taunter.uid)
	_check(battle._select_target(melee_enemy, battle.allies) == taunter)
	var bastion := _special_unit("guardian", "shield", "bastion", Vector2(300, 100))
	var first_ally := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2(250, 100))
	var second_ally := UnitInstance.new(UnitData.new("archer", "ally"), Vector2(200, 100))
	battle = BattleSystem.new()
	battle.setup([bastion, first_ally, second_ally], [UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(700, 100))])
	_check(first_ally.shield_hp > 0.0 and second_ally.shield_hp > 0.0)
	var last_stand := _special_unit("guardian", "armor", "last_stand", Vector2(300, 100))
	last_stand.hp = 10.0
	battle = BattleSystem.new()
	battle.setup([last_stand], [UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(700, 100))])
	battle._apply_damage(last_stand, 999.0)
	_check(is_equal_approx(last_stand.hp, 1.0) and last_stand.invulnerable_remaining > 0.0)
	_check(is_equal_approx(battle._apply_damage(last_stand, 999.0), 0.0))
	var sunderer := _special_unit("guardian", "sword", "sunder", Vector2(300, 100))
	var armored := UnitInstance.new(UnitData.new("armored", "enemy"), Vector2(340, 100))
	battle = BattleSystem.new()
	battle.setup([sunderer], [armored])
	battle._try_attack(sunderer, armored)
	_check(armored.sunder_stacks == 1 and battle._effective_armor(armored) < armored.data.armor)
	var wall := _special_unit("guardian", "shield", "living_wall", Vector2(300, 100))
	var protected := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2(250, 100))
	battle = BattleSystem.new()
	battle.setup([wall, protected], [UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(700, 100))])
	battle._apply_damage(protected, 50.0)
	_check(is_equal_approx(protected.hp, 100.0))

func _archer_specials_self_check() -> void:
	var piercing := _special_unit("archer", "bow", "piercing", Vector2(100, 100))
	var targets: Array = []
	for x in [340.0, 370.0, 400.0]:
		targets.append(UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(x, 100)))
	var battle := BattleSystem.new()
	battle.setup([piercing], targets)
	battle._try_attack(piercing, targets[0])
	_check(targets[1].hp < targets[1].data.max_hp and targets[2].hp < targets[2].data.max_hp)
	var marker := _special_unit("archer", "bow", "hunter_mark", Vector2(100, 100))
	marker.attacks_made = 3
	var marked_target := UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(340, 100))
	battle = BattleSystem.new()
	battle.setup([marker], [marked_target])
	battle._try_attack(marker, marked_target)
	_check(marked_target.marked_remaining > 0.0)
	var volley := _special_unit("archer", "crossbow", "volley", Vector2(100, 100))
	var cluster: Array = []
	for x in [340.0, 360.0, 380.0]:
		cluster.append(UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(x, 100)))
	battle = BattleSystem.new()
	battle.setup([volley], cluster)
	battle._process_ally_special(volley)
	_check(cluster.all(func(unit: UnitInstance) -> bool: return unit.hp < unit.data.max_hp))
	var executioner := _special_unit("archer", "bow", "execute", Vector2(100, 100))
	var weak_enemy := UnitInstance.new(UnitData.new("swarmer", "enemy"), Vector2(340, 100))
	weak_enemy.hp = 4.0
	battle = BattleSystem.new()
	battle.setup([executioner], [weak_enemy])
	battle._try_attack(executioner, weak_enemy)
	_check(not weak_enemy.is_alive())
	var kinetic := _special_unit("archer", "bow", "knockback", Vector2(100, 100))
	var knocked := UnitInstance.new(UnitData.new("swarmer", "enemy"), Vector2(340, 100))
	kinetic.face_point(knocked.position)
	battle = BattleSystem.new()
	battle.setup([kinetic], [knocked])
	battle._try_attack(kinetic, knocked)
	_check(knocked.position.x > 340.0 and knocked.cooldown >= 1.0)


func _healer_specials_self_check() -> void:
	var reviver := _special_unit("healer", "staff", "revive", Vector2(100, 100))
	var fallen := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2(250, 100))
	var battle := BattleSystem.new()
	battle.setup([reviver, fallen], [UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(700, 100))])
	battle._apply_damage(fallen, 999.0)
	_check(fallen.revive_remaining > 0.0)
	battle.step(2.0)
	_check(fallen.is_alive() and fallen.hp > 0.0)
	var cleanser := _special_unit("healer", "staff", "cleanse", Vector2(100, 100))
	var debuffed := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2(200, 100))
	debuffed.hp = 50.0
	debuffed.stun_remaining = 1.0
	debuffed.marked_remaining = 4.0
	debuffed.sunder_stacks = 3
	battle = BattleSystem.new()
	battle.setup([cleanser, debuffed], [UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(700, 100))])
	battle._try_heal(cleanser)
	_check(debuffed.stun_remaining == 0.0 and debuffed.marked_remaining == 0.0 and debuffed.sunder_stacks == 0)
	_check(debuffed.control_immune_remaining > 0.0)
	var linker := _special_unit("healer", "totem", "life_link", Vector2(100, 100))
	var first := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2(200, 100))
	var second := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2(250, 100))
	first.hp = 50.0
	second.hp = 70.0
	battle = BattleSystem.new()
	battle.setup([linker, first, second], [UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(700, 100))])
	battle._process_ally_special(linker)
	_check(first.link_partner_uid == second.uid and second.link_partner_uid == first.uid)
	battle._apply_damage(first, 40.0)
	_check(first.hp > 10.0 and second.hp < 70.0)
	var ring := _special_unit("healer", "staff", "healing_ring", Vector2(100, 100))
	var ring_target := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2(200, 100))
	ring_target.hp = 50.0
	battle = BattleSystem.new()
	battle.setup([ring, ring_target], [UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(700, 100))])
	battle._process_ally_special(ring)
	_check(ring_target.hp > 50.0 and ring_target.haste_remaining > 0.0)
	var prayer := _special_unit("healer", "staff", "last_prayer", Vector2(100, 100))
	var prayer_target := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2(200, 100))
	prayer_target.hp = 50.0
	battle = BattleSystem.new()
	battle.setup([prayer, prayer_target], [UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(700, 100))])
	battle._apply_damage(prayer, 999.0)
	_check(prayer_target.hp > 50.0 and prayer_target.shield_hp > 0.0)

func _universal_specials_self_check() -> void:
	var charge := _special_unit("guardian", "armor", "death_charge", Vector2(300, 100))
	var nearby := UnitInstance.new(UnitData.new("swarmer", "enemy"), Vector2(340, 100))
	var battle := BattleSystem.new()
	battle.setup([charge], [nearby])
	battle._apply_damage(charge, 999.0)
	_check(not nearby.is_alive())
	var trance := _special_unit("guardian", "armor", "battle_trance", Vector2(300, 100))
	trance.hp = 40.0
	var trance_target := UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(340, 100))
	battle = BattleSystem.new()
	battle.setup([trance], [trance_target])
	_check(battle._attack_rate(trance) > trance.data.attacks_per_second)
	battle._try_attack(trance, trance_target)
	_check(trance.hp > 40.0)
	var rift_unit := _special_unit("guardian", "armor", "rift", Vector2(300, 100))
	rift_unit.attacks_made = 4
	var rift_target := UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(340, 100))
	battle = BattleSystem.new()
	battle.setup([rift_unit], [rift_target])
	battle._try_attack(rift_unit, rift_target)
	_check(battle.rifts.size() == 1 and battle._inside_rift(rift_target))
	_check(battle._movement_rate(rift_target) < rift_target.data.speed)
	var echo := _special_unit("guardian", "armor", "echo", Vector2(300, 100))
	echo.attacks_made = 4
	var echo_target := UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(340, 100))
	battle = BattleSystem.new()
	battle.setup([echo], [echo_target])
	battle._try_attack(echo, echo_target)
	_check(is_equal_approx(echo_target.data.max_hp - echo_target.hp, echo.data.damage * 1.5))

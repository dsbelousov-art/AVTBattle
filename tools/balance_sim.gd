extends SceneTree

var RunState: Node
var RNG: Node
var EventBus: Node
var _runs: int = 1000
var _campaigns: int = 0
var _campaign_runs: int = 10
var _no_spins_from: int = 6
var _preview_loot: bool = false
var _self_check_only: bool = false
var _preview_magic: bool = false
var _reel := ReelSystem.new()
var _summons := SummonSystem.new()
var _waves := WaveSystem.new()
var _bets := BetSystem.new()
var _army_save := ArmySaveSystem.new()
var _loot := LootSystem.new()
var _inventory := InventorySystem.new()

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	EventBus = root.get_node("EventBus")
	RNG = root.get_node("RNG")
	RunState = root.get_node("RunState")
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--runs="):
			_runs = maxi(1, int(argument.trim_prefix("--runs=")))
		elif argument.begins_with("--campaigns="):
			_campaigns = maxi(0, int(argument.trim_prefix("--campaigns=")))
		elif argument.begins_with("--campaign-runs="):
			_campaign_runs = maxi(1, int(argument.trim_prefix("--campaign-runs=")))
		elif argument.begins_with("--no-spins-from="):
			_no_spins_from = maxi(1, int(argument.trim_prefix("--no-spins-from=")))
		elif argument == "--preview-loot":
			_preview_loot = true
		elif argument == "--self-check-only":
			_self_check_only = true
		elif argument == "--preview-magic":
			_preview_magic = true
	print("Проверка контрактов...")
	_self_check()
	if _self_check_only:
		print("OK. Все проверки завершены.")
		quit()
		return
	if _preview_loot:
		_show_loot_preview()
		return
	if _preview_magic:
		_show_magic_preview()
		return
	print("OK. Прогонов на стратегию: %d" % _runs)
	var report := {"runs_per_strategy": _runs, "run_number": 1, "strategies": {}}
	for strategy in ["x1", "x3", "random"]:
		var started := Time.get_ticks_msec()
		var strategy_report := _simulate_strategy(strategy)
		strategy_report.erase("final_army")
		strategy_report.erase("final_backpack")
		report["strategies"][strategy] = strategy_report
		print("Стратегия %s завершена за %.2f сек" % [strategy, (Time.get_ticks_msec() - started) / 1000.0])
		_print_summary(strategy, strategy_report)
	if _campaigns > 0:
		report["campaign"] = _simulate_campaign("x1")
	var file := FileAccess.open("res://tools/balance_report.json", FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(report, "\t"))
		print("Отчёт: res://tools/balance_report.json")
	else:
		push_error("Не удалось записать отчёт")
	quit()

func _simulate_strategy(strategy: String, run_number: int = 1, inherited_army: Array = [], spin_limit: int = -1, fixed_seed: int = 0, log_details: bool = true, inherited_meta: Dictionary = {}) -> Dictionary:
	var wave_stats: Array = []
	for index in range(10):
		wave_stats.append({"attempts": 0, "wins": 0, "gold_total": 0, "battle_seconds": 0.0, "units_lost": 0, "loot_total": 0, "legendary_total": 0, "loot_gold_total": 0})
	var distribution: Dictionary = {}
	var run_wins: int = 0
	var reached_total: float = 0.0
	var duration_total: float = 0.0
	var initial_army: Array = BalanceData.get_data()["run"]["starting_army"].duplicate()
	initial_army.append_array(inherited_army)
	for run_index in range(1, _runs + 1):
		RunState.start_run(fixed_seed if fixed_seed > 0 else run_index)
		RunState.run_number = run_number
		RunState.inherited_army = initial_army.duplicate(true)
		RunState.army_roster = initial_army.duplicate(true)
		RunState.backpack = inherited_meta.get("backpack", []).duplicate(true)
		RunState.next_item_uid = maxi(1, int(inherited_meta.get("next_item_uid", 1)))
		RunState.legendary_pity = maxi(0, int(inherited_meta.get("legendary_pity", 0)))
		RunState.normalize_army()
		var highest_wave: int = 1
		var run_duration: float = 0.0
		var run_complete: bool = false
		while not run_complete:
			var wave: int = RunState.wave
			highest_wave = maxi(highest_wave, wave)
			var stats: Dictionary = wave_stats[wave - 1]
			if log_details and _runs == 1:
				print("    seed %d, %s, волна %d, золото %d" % [run_index, strategy, wave, RunState.gold])
			stats["attempts"] += 1
			_choose_stake(strategy)
			var allies := _summons.create_allies(RunState.army_roster)
			var available_spins := int(BalanceData.get_data()["run"]["spins_per_wave"])
			var spins := available_spins if spin_limit < 0 else mini(available_spins, spin_limit)
			for spin_index in range(spins):
				if not RunState.pay_spin():
					break
				var spin := _reel.spin(RunState.reel)
				var effects := _summons.resolve(spin)
				allies.append_array(_summons.create_allies(effects["units"], allies))
				RunState.add_gold(int(effects["gold"]))
				RunState.damage_bonus += float(effects["damage_bonus"])
				RunState.spins_left -= 1
				run_duration += float(BalanceData.get_data()["timing"]["spin_seconds"])
			if log_details and _runs == 1:
				print("      спины завершены, союзников: %d" % allies.size())
			RunState.battle_loot_bonuses = _loot.army_bonuses_from_units(allies)
			var battle := BattleSystem.new()
			battle.record_events = false
			var result := battle.simulate(allies, _waves.create_enemies(wave, RunState.run_number), RunState.damage_bonus)
			if log_details and _runs == 1:
				print("      бой завершён: %.1f сек" % result.duration)
			RunState.spins_left = 0
			var loot_report := _loot.resolve_after_battle(allies, battle.enemies)
			RunState.army_roster = _army_save.snapshot(allies)
			_inventory.auto_equip()
			var gray_sale := _inventory.sell_all_gray()
			stats["loot_total"] += int(loot_report["drops"].size())
			stats["legendary_total"] += int(loot_report["drops"].filter(func(item: Dictionary) -> bool: return item["quality"] == "orange").size())
			stats["loot_gold_total"] += int(gray_sale.get("total", 0))
			var reward := BalanceData.wave_reward(wave)
			var gold_delta := _bets.resolve(RunState.stake, RunState.multiplier, reward, result.victory)
			RunState.add_gold(gold_delta)
			RunState.record_wave(result, gold_delta)
			stats["wins"] += int(result.victory)
			stats["gold_total"] += RunState.gold
			stats["battle_seconds"] += result.duration
			stats["units_lost"] += maxi(0, allies.size() - result.surviving_allies)
			run_duration += result.duration + float(BalanceData.get_data()["timing"]["estimated_decision_seconds_per_wave"])
			if wave == 10:
				run_wins += int(result.victory)
				RunState.won = result.victory
				RunState.finished = true
				run_complete = true
			elif RunState.should_end_run(result.victory, result.surviving_allies):
				RunState.finished = true
				run_complete = true
			else:
				_bot_shop()
				RunState.advance_wave()
		distribution[str(highest_wave)] = int(distribution.get(str(highest_wave), 0)) + 1
		reached_total += highest_wave
		duration_total += run_duration
		if run_index % 100 == 0:
			print("  %s: %d / %d" % [strategy, run_index, _runs])
	return {
		"run_win_rate": float(run_wins) / _runs,
		"average_reached_wave": reached_total / _runs,
		"average_estimated_minutes": duration_total / _runs / 60.0,
		"reached_wave_distribution": distribution,
		"waves": _format_wave_stats(wave_stats),
		"final_army": RunState.army_roster,
		"final_backpack": RunState.backpack,
		"next_item_uid": RunState.next_item_uid,
		"legendary_pity": RunState.legendary_pity
	}

func _simulate_campaign(strategy: String) -> Dictionary:
	var run_stats: Array = []
	for run_number in range(_campaign_runs):
		run_stats.append({"attempts": 0, "wins": 0, "battles": 0, "units_lost": 0, "army_total": 0, "level_total": 0})
	for campaign_index in range(_campaigns):
		var army: Array = []
		var meta: Dictionary = {}
		for run_number in range(1, _campaign_runs + 1):
			var spin_limit := -1 if run_number < _no_spins_from else 0
			var result := _simulate_strategy(strategy, run_number, army, spin_limit, campaign_index * _campaign_runs + run_number, false, meta)
			army = result["final_army"]
			meta = {"backpack": result["final_backpack"], "next_item_uid": result["next_item_uid"], "legendary_pity": result["legendary_pity"]}
			var stats: Dictionary = run_stats[run_number - 1]
			stats["attempts"] += 1
			stats["wins"] += int(result["run_win_rate"])
			stats["army_total"] += army.size()
			for unit in army:
				stats["level_total"] += int(unit["level"])
			for wave in result["waves"]:
				stats["battles"] += int(wave["attempts"])
				stats["units_lost"] += int(wave["units_lost"])
	for run_number in range(run_stats.size()):
		var stats: Dictionary = run_stats[run_number]
		stats["run"] = run_number + 1
		stats["win_rate"] = float(stats["wins"]) / _campaigns
		stats["average_army_size"] = float(stats["army_total"]) / _campaigns
		stats["average_unit_level"] = float(stats["level_total"]) / maxi(1, int(stats["army_total"]))
		stats["losses_per_battle"] = float(stats["units_lost"]) / maxi(1, int(stats["battles"]))
		stats.erase("wins")
		stats.erase("army_total")
		stats.erase("level_total")
	print("\n=== Кампания %s: спины до забега %d, затем без спинов ===" % [strategy, _no_spins_from])
	for stats in run_stats:
		print("Забег %2d: побед %5.1f%% | потерь за бой %.2f | армия %.1f | средний уровень %.1f" % [stats["run"], stats["win_rate"] * 100, stats["losses_per_battle"], stats["average_army_size"], stats["average_unit_level"]])
	return {"campaigns": _campaigns, "no_spins_from": _no_spins_from, "runs": run_stats}

func _choose_stake(strategy: String) -> void:
	var affordable: Array = []
	for bet in BalanceData.get_data()["bets"]:
		if RunState.gold >= int(bet["stake"]):
			affordable.append(int(bet["stake"]))
	if affordable.is_empty():
		RunState.choose_bet(0)
		return
	match strategy:
		"x1":
			RunState.choose_bet(affordable[0])
		"x3":
			RunState.choose_bet(affordable.back())
		"random":
			RunState.choose_bet(RNG.pick(affordable))

func _bot_shop() -> void:
	var shop := ShopSystem.new()
	while RunState.reel.size() > int(BalanceData.get_data()["run"]["min_reel_size"]):
		var empty_index: int = RunState.reel.find("empty")
		if empty_index < 0 or RunState.gold < shop.removal_cost():
			break
		shop.remove_symbol(empty_index)
	var safety: int = 0
	while RunState.gold > 40 and RunState.reel.size() < int(BalanceData.get_data()["run"]["max_reel_size"]) and safety < 20:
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
		if not purchased:
			break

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
			"average_gray_sale_gold": float(entry["loot_gold_total"]) / attempts if attempts > 0 else 0.0
		})
	return result

func _print_summary(strategy: String, data: Dictionary) -> void:
	print("\n=== %s ===" % strategy)
	print("Побед в забеге: %.1f%% | средняя волна: %.2f | оценка длины: %.2f мин" % [data["run_win_rate"] * 100, data["average_reached_wave"], data["average_estimated_minutes"]])
	print("Распределение: %s" % JSON.stringify(data["reached_wave_distribution"]))
	for wave in data["waves"]:
		if int(wave["attempts"]) > 0:
			print("Волна %2d: побед %5.1f%% | золото %6.1f | бой %4.1f сек | потерь %.2f | лут %.2f | попыток %d" % [wave["wave"], wave["win_rate"] * 100, wave["average_gold"], wave["average_battle_seconds"], wave["losses_per_battle"], wave["average_loot"], wave["attempts"]])
	print("")

func _self_check() -> void:
	var initial_reel: Array = BalanceData.get_data()["run"]["starting_reel"]
	assert(initial_reel.size() == 10 and not initial_reel.has("gold") and not initial_reel.has("charge"))
	var expected_rewards := [24, 30, 36, 42, 60, 54, 60, 72, 84, 120]
	for wave_index in range(10):
		assert(int(BalanceData.wave_data(wave_index + 1)["reward"]) == expected_rewards[wave_index])
	RunState.start_run(12345)
	assert(RunState.army_roster == ["guardian", "archer", "healer"])
	for index in range(100):
		var result := _reel.spin(RunState.reel)
		assert(result.grid.size() == 9)
		assert(result.winning_lines == _reel.evaluate(result.grid))
	var gold_grid := ["gold", "gold", "gold", "gold", "gold", "gold", "gold", "gold", "gold"]
	var gold_result := SpinResult.new(gold_grid, _reel.evaluate(gold_grid))
	var gold_effects := _summons.resolve(gold_result)
	assert(gold_result.winning_lines.size() == 8 and gold_effects["units"].size() == 8 and gold_effects["gold"] == 120)
	var charge_grid := ["charge", "charge", "charge", "charge", "charge", "charge", "charge", "charge", "charge"]
	var charge_result := SpinResult.new(charge_grid, _reel.evaluate(charge_grid))
	var charge_effects := _summons.resolve(charge_result)
	assert(charge_effects["units"].size() == 8 and is_equal_approx(charge_effects["damage_bonus"], 2.0))
	var diagonal := ["guardian", "empty", "archer", "empty", "guardian", "empty", "healer", "empty", "guardian"]
	var diagonal_wins := _reel.evaluate(diagonal)
	assert(diagonal_wins.size() == 1 and diagonal_wins[0]["line"] == 3)
	var anti_diagonal := ["empty", "empty", "archer", "empty", "archer", "empty", "archer", "empty", "empty"]
	var anti_wins := _reel.evaluate(anti_diagonal)
	assert(anti_wins.size() == 1 and anti_wins[0]["line"] == 4)
	var vertical := ["guardian", "empty", "empty", "guardian", "empty", "empty", "guardian", "empty", "empty"]
	var vertical_wins := _reel.evaluate(vertical)
	assert(vertical_wins.size() == 1 and vertical_wins[0]["line"] == 5)
	var column_result := _reel.spin_column(vertical, 1, RunState.reel)
	for cell_index in range(9):
		if cell_index % 3 != 1:
			assert(column_result.grid[cell_index] == vertical[cell_index])
	var no_duplicate_effects := _summons.resolve(column_result, [])
	assert(no_duplicate_effects["units"].is_empty() and no_duplicate_effects["gold"] == 0 and no_duplicate_effects["damage_bonus"] == 0.0)
	RunState.reroll_used = true
	RunState.reset_wave()
	assert(not RunState.reroll_used)
	RunState.start_run(1)
	var spin_costs: Array = BalanceData.get_data()["run"]["spin_costs"]
	assert(RunState.next_spin_cost() == int(spin_costs[0]) and RunState.pay_spin())
	RunState.spins_left = 2
	var gold_before: int = RunState.gold
	assert(RunState.next_spin_cost() == int(spin_costs[1]) and RunState.pay_spin() and RunState.gold == gold_before - int(spin_costs[1]))
	RunState.spins_left = 1
	RunState.gold = int(spin_costs[2]) - 1
	assert(RunState.next_spin_cost() == int(spin_costs[2]) and not RunState.pay_spin() and RunState.gold == int(spin_costs[2]) - 1)
	RunState.start_run(1)
	assert(RunState.choose_bet(0) and RunState.stake == 0 and RunState.gold == 50)
	assert(_bets.resolve(0, 1, 12, true) == 6 and _bets.resolve(0, 1, 12, false) == 0)
	assert(RunState.choose_bet(10) and RunState.gold == 40)
	assert(_bets.resolve(RunState.stake, RunState.multiplier, 12, true) == 22)
	RunState.start_run(2)
	assert(RunState.choose_bet(30) and RunState.gold == 20)
	assert(_bets.resolve(RunState.stake, RunState.multiplier, 12, false) == 0 and RunState.gold == 20)
	RunState.start_run(3)
	RunState.gold = 5
	assert(RunState.choose_bet(60) and RunState.stake == 0 and RunState.multiplier == 1)
	assert(RunState.should_end_run(false, 3) and not RunState.should_end_run(true, 0))
	var first_allies := _summons.create_allies(["guardian", "archer"])
	var second_allies := _summons.create_allies(["guardian", "archer"])
	var first_battle := BattleSystem.new().simulate(first_allies, _waves.create_enemies(1))
	var second_battle := BattleSystem.new().simulate(second_allies, _waves.create_enemies(1))
	assert(first_battle.victory == second_battle.victory)
	assert(is_equal_approx(first_battle.duration, second_battle.duration))
	var duel_allies := _summons.create_allies(["guardian"])
	var duel_enemies := [UnitInstance.new(UnitData.new("armored", "enemy"), Vector2(735, 170))]
	var duel := BattleSystem.new().simulate(duel_allies, duel_enemies)
	assert(duel.duration < float(BalanceData.get_data()["battle"]["max_seconds"]), "Рыцарь и Броневик должны сблизиться и завершить дуэль")
	assert(duel.log.filter(func(event: Dictionary) -> bool: return event["kind"] == "attack").size() >= 2)
	var leveled: UnitInstance = _summons.create_allies(["guardian"])[0]
	leveled.hp = 50
	var old_damage: float = leveled.data.damage
	assert(leveled.gain_experience(float(leveled.experience_required()) / float(BalanceData.get_data()["progression"]["xp_gain_multiplier"])) == 1)
	assert(leveled.level == 2 and leveled.hp == leveled.data.max_hp and leveled.data.damage > old_damage)
	var packed := _summons.create_allies(["guardian", "guardian"])
	packed[1].position = packed[0].position
	var separation_battle := BattleSystem.new()
	separation_battle.setup(packed, [UnitInstance.new(UnitData.new("swarmer", "enemy"), Vector2(850, 170))])
	separation_battle.step(0.1)
	assert(packed[0].position.distance_to(packed[1].position) >= float(BalanceData.get_data()["battle"]["collision_radius"]) * 2.0 - 0.25)
	assert(packed[0].attack_direction >= 0 and packed[0].attack_direction < 8)
	var base_enemies := _waves.create_enemies(1, 1)
	var scaled_enemies := _waves.create_enemies(1, 5)
	var scaling: Dictionary = BalanceData.get_data()["run_scaling"]
	var extra := mini(int(scaling["max_extra_enemies"]), 4 * int(scaling["extra_enemies_per_run"]))
	assert(base_enemies.size() == 3 and scaled_enemies.size() == 3 + extra)
	assert(scaled_enemies[0].level == 13 and scaled_enemies[0].data.max_hp > base_enemies[0].data.max_hp)
	assert(base_enemies.all(func(unit: UnitInstance) -> bool: return unit.data.id == "swarmer"))
	assert(scaled_enemies.all(func(unit: UnitInstance) -> bool: return unit.data.id == "swarmer"))
	var boss_one: UnitInstance = _waves.create_enemies(5, 1).filter(func(unit: UnitInstance) -> bool: return unit.data.is_boss)[0]
	var boss_two: UnitInstance = _waves.create_enemies(5, 2).filter(func(unit: UnitInstance) -> bool: return unit.data.is_boss)[0]
	var final_boss: UnitInstance = _waves.create_enemies(10, 5).filter(func(unit: UnitInstance) -> bool: return unit.data.is_boss)[0]
	assert(boss_one.data.id == "bruiser" and boss_two.data.id == "ravager" and final_boss.data.id == "casino_king")
	assert(boss_one.data.id != boss_two.data.id and final_boss.data.is_boss)
	var ordered := _summons.create_allies(["guardian", "guardian", "archer", "archer", "archer", "healer"])
	assert(ordered[0].position.x > ordered[2].position.x and ordered[1].position.x > ordered[2].position.x)
	assert(is_equal_approx(ordered[2].position.x, ordered[5].position.x))
	assert(ordered[5].position.y > ordered[2].position.y and ordered[5].position.y < ordered[4].position.y)
	FormationSystem.new().apply_allies(ordered, "two_sides")
	var has_left: bool = ordered.any(func(unit: UnitInstance) -> bool: return unit.position.x < 450.0)
	var has_right: bool = ordered.any(func(unit: UnitInstance) -> bool: return unit.position.x > 450.0)
	assert(has_left and has_right)
	FormationSystem.new().apply_allies(ordered, "circle")
	assert(ordered[0].position.distance_to(Vector2(450, 170)) > ordered[2].position.distance_to(Vector2(450, 170)))
	var formation := _summons.create_allies(["guardian", "archer"])
	formation[1].position.x = formation[0].position.x + 10.0
	var formation_battle := BattleSystem.new()
	formation_battle.setup(formation, [UnitInstance.new(UnitData.new("swarmer", "enemy"), Vector2(850, 170))])
	for step_index in range(10):
		formation_battle.step(0.1)
	assert(formation[1].position.x <= formation[0].position.x - 25.0, "Стрелок должен держаться за Рыцарем")
	var five_archers := _summons.create_allies(["archer", "archer", "archer", "archer", "archer"])
	for archer in five_archers:
		archer.set_progress(5, 0.0, archer.data.max_hp)
	var archer_battle := BattleSystem.new()
	archer_battle.record_events = false
	var archer_result := archer_battle.simulate(five_archers, _waves.create_enemies(10, 5))
	assert(not archer_result.victory, "Пять Стрелков 5-го уровня не должны побеждать боссов 5-го забега")
	var default_reward := BalanceData.wave_reward(1)
	BalanceData.write_value(["run", "reward_multiplier"], 2.0)
	assert(BalanceData.wave_reward(1) == default_reward * 2)
	BalanceData.write_value(["run", "spin_costs", 0], 7)
	assert(int(BalanceData.read_value(["run", "spin_costs", 0])) == 7)
	BalanceData.reset_to_defaults()
	assert(BalanceData.wave_reward(1) == default_reward and int(BalanceData.read_value(["run", "spin_costs", 0])) == 0)
	_editor_self_check()
	_loot_self_check()
	_magic_self_check()
	var run_screen = load("res://src/ui/run_screen.gd").new()
	RunState.start_run(1)
	run_screen._phase = "bet"
	assert(run_screen._can_edit_wave())
	RunState.spins_left -= 1
	assert(not run_screen._can_edit_wave())
	RunState.spins_left = int(BalanceData.get_data()["run"]["spins_per_wave"])
	run_screen._pending_result = SpinResult.new(["empty", "empty", "empty", "empty", "empty", "empty", "empty", "empty", "empty"], [])
	assert(not run_screen._can_edit_wave())
	run_screen._pending_result = null
	assert(is_equal_approx(run_screen._battle_time_scale(), 1.0))
	run_screen._awaiting_spell_target = true
	assert(is_equal_approx(run_screen._battle_time_scale(), 0.25))
	run_screen._awaiting_spell_target = false
	assert(is_equal_approx(run_screen._battle_time_scale(), 1.0))
	run_screen.free()
	var balance_screen: Node = load("res://scenes/screens/balance_screen.tscn").instantiate()
	root.add_child(balance_screen)
	assert(balance_screen.get_child_count() > 0)
	var reel_editor: StartingReelEditor = balance_screen._starting_reel_editor
	var initial_reel_size := int(BalanceData.get_data()["run"]["starting_reel"].size())
	reel_editor._add_symbol("gold")
	assert(int(BalanceData.get_data()["run"]["starting_reel"].size()) == initial_reel_size + 1)
	reel_editor._remove_symbol(initial_reel_size)
	assert(int(BalanceData.get_data()["run"]["starting_reel"].size()) == initial_reel_size)
	balance_screen.queue_free()
	assert(not JSON.stringify(RunState.serialize()).is_empty())


func _editor_self_check() -> void:
	for art_id in UnitArt.ASSET_ORDER:
		assert(UnitArt.portrait(art_id) != null)
	BalanceData.get_data()["allies"]["guardian"]["texture"] = "bruiser"
	var reskinned: UnitInstance = _summons.create_allies(["guardian"])[0]
	assert(reskinned.data.texture_id == "bruiser" and UnitAnimation.profile_for(reskinned) == "orc")
	BalanceData.reset_to_defaults()
	var unit_editor := UnitEditor.new()
	root.add_child(unit_editor)
	var unit_id := unit_editor.create_unit("allies")
	assert(BalanceData.get_data()["allies"].has(unit_id) and BalanceData.get_data()["symbols"].has(unit_id))
	unit_editor._assign_art("bruiser", "allies", unit_id)
	var created: UnitInstance = _summons.create_allies([unit_id])[0]
	assert(created.data.texture_id == "bruiser" and UnitAnimation.profile_for(created) == "orc")
	unit_editor._swap_art({"section": "allies", "unit_id": unit_id}, {"section": "allies", "unit_id": "archer"})
	assert(BalanceData.read_value(["allies", unit_id, "texture"]) == "archer")
	assert(BalanceData.read_value(["allies", "archer", "texture"]) == "bruiser")
	unit_editor.queue_free()
	BalanceData.reset_to_defaults()
	var wave_editor := WaveEditor.new()
	wave_editor.wave = 1
	wave_editor.run_number = 1
	root.add_child(wave_editor)
	assert(wave_editor._rows.get_child_count() == BalanceData.get_data()["enemies"].size())
	wave_editor.queue_free()
	var original_path := BalanceData.save_path
	BalanceData.save_path = "user://editor_self_check.json"
	for revision in range(6):
		var previous := BalanceData.wave_snapshot(1)
		assert(BalanceData.save_wave_configuration(1, {"swarmer": revision + 4}, "Проверка %d" % revision, previous))
	assert(BalanceData.wave_history(1).size() == 5)
	assert(BalanceData.wave_history(1)[0]["comment"] == "Проверка 4")
	assert(BalanceData.restore_wave_configuration(1, 4))
	assert(int(BalanceData.wave_data(1)["enemies"]["swarmer"]) == 4)
	assert(BalanceData.wave_data(1)["comment"] == "Проверка 0")
	assert(BalanceData.wave_history(1).size() == 5)
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(BalanceData.save_path))
	assert(saved is Dictionary and int(saved["waves"][0]["enemies"]["swarmer"]) == 4)
	BalanceData.save_path = original_path
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://editor_self_check.json"))
	BalanceData.reload()
	assert(int(BalanceData.wave_data(1)["enemies"]["swarmer"]) == 3)
	assert(BalanceData.save_units_csv("user://units_self_check.csv"))
	var csv := FileAccess.get_file_as_string("user://units_self_check.csv")
	assert(csv.contains("side,id") and csv.contains("guardian") and csv.contains("comment"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://units_self_check.csv"))


func _loot_self_check() -> void:
	RunState.start_run(424242)
	RunState.normalize_army()
	assert(_loot.drop_count(0.0, 1.5) == 0)
	assert(_loot.drop_count(1.0, 0.0) == 1)
	assert(_loot.drop_count(1.0, 1.0) == 2)
	for roll_index in range(100):
		assert(_loot._roll_quality(false, 100.0) != "orange")
	var regular_enemies: Array = []
	for enemy_index in range(100):
		var enemy := UnitInstance.new(UnitData.new("swarmer", "enemy"), Vector2.ZERO)
		enemy.hp = 0.0
		regular_enemies.append(enemy)
	var default_drop_chance := float(BalanceData.read_value(["loot", "regular_drop_chance"]))
	BalanceData.write_value(["loot", "regular_drop_chance"], 1.0)
	var guaranteed_drops := _loot.generate_drops([regular_enemies[0]], {"quantity": 0.0, "quality": 1.0, "sale": 1.0}, 1, 1)
	assert(guaranteed_drops.size() == 1)
	BalanceData.write_value(["loot", "regular_drop_chance"], default_drop_chance)
	var regular_drops := _loot.generate_drops(regular_enemies, {"quantity": 0.0, "quality": 100.0, "sale": 1.0}, 1, 1)
	assert(not regular_drops.is_empty())
	assert(regular_drops.all(func(item: Dictionary) -> bool: return item["quality"] != "orange"))
	var boss := UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2.ZERO)
	boss.hp = 0.0
	RunState.legendary_pity = int(BalanceData.get_data()["loot"]["pity_bosses"])
	var boss_drops := _loot.generate_drops([boss], {"quantity": 0.0, "quality": 1.0, "sale": 1.0}, 5, 1)
	assert(not boss_drops.is_empty())
	assert(boss_drops.all(func(item: Dictionary) -> bool: return item["quality"] in ["blue", "purple", "orange"]))
	assert(boss_drops.any(func(item: Dictionary) -> bool: return item["quality"] == "orange"))
	assert(boss_drops.all(func(item: Dictionary) -> bool: return item["quality"] in ["blue"] or not str(item.get("special", "")).is_empty()))
	assert(boss_drops.any(func(item: Dictionary) -> bool: return not str(item.get("special", "")).is_empty()))
	assert(RunState.legendary_pity == 0)
	RunState.next_item_uid = 10000
	var sword := _test_item(9001, "sword", "green", {"damage_pct": 0.2})
	RunState.backpack = [sword]
	assert(_inventory.equip(0, 9001)["success"])
	assert(RunState.backpack.is_empty())
	var guardian: UnitInstance = _summons.create_allies(RunState.army_roster)[0]
	var base_guardian: UnitInstance = _summons.create_allies(["guardian"])[0]
	assert(is_equal_approx(guardian.data.damage, base_guardian.data.damage * 1.2))
	assert(is_equal_approx(guardian.clone().data.damage, guardian.data.damage))
	var bow := _test_item(9002, "bow", "blue", {"damage_pct": 0.25})
	RunState.backpack.append(bow)
	assert(not _inventory.equip(0, 9002)["success"])
	assert(_inventory.equip(1, 9002)["success"])
	var axe := _test_item(9003, "axe", "blue", {"damage_pct": 0.3})
	RunState.backpack.append(axe)
	assert(_inventory.equip(0, 9003)["success"])
	assert(not _inventory.item_by_uid(9001).is_empty())
	assert(_inventory.item_by_uid(9003).is_empty())
	var gray_armor := _test_item(9004, "armor", "gray", {"hp_pct": 0.2, "armor": 0.1})
	RunState.backpack.append(gray_armor)
	assert(_inventory.equip(0, 9004)["success"])
	guardian = _summons.create_allies(RunState.army_roster)[0]
	assert(is_equal_approx(guardian.data.max_hp, roundf(base_guardian.data.max_hp * 1.2)))
	assert(is_equal_approx(guardian.data.armor, 0.1))
	var staff := _test_item(9005, "staff", "purple", {"healing_pct": 0.5, "damage_pct": 0.5})
	assert(not ItemInstance.new(staff).stats.has("damage_pct"))
	RunState.backpack.append(staff)
	assert(_inventory.equip(2, 9005)["success"])
	var healer: UnitInstance = _summons.create_allies([RunState.army_roster[2]])[0]
	assert(is_equal_approx(healer.data.heal_per_second, 12.0))
	assert(is_equal_approx(healer.data.damage, float(BalanceData.ally_data("healer")["damage"])))
	var sale_gray := _test_item(9010, "amulet", "gray", {})
	sale_gray["sale_coefficient"] = 1.5
	RunState.backpack.append(sale_gray)
	RunState.backpack.append(_test_item(9011, "amulet", "green", {}))
	RunState.backpack.append(_test_item(9012, "amulet", "orange", {}))
	var sale := _inventory.gray_sale()
	var gold_before: int = RunState.gold
	var sale_result := _inventory.sell_all_gray()
	assert(sale_result["success"] and RunState.gold == gold_before + int(sale["total"]))
	assert(_inventory.gray_sale()["count"] == 0)
	assert(not _inventory.equipped_item(0, "armor").is_empty())
	assert(not _inventory.item_by_uid(9011).is_empty() and not _inventory.item_by_uid(9012).is_empty())
	var dead := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2.ZERO)
	dead.hp = 0.0
	dead.equipment = {
		"weapon": _test_item(9100, "sword", "orange", {}),
		"offhand": _test_item(9101, "shield", "blue", {}),
		"armor": _test_item(9102, "armor", "green", {}),
		"amulet": _test_item(9103, "amulet", "gray", {})
	}
	var recovery := _loot.recover_from_dead([dead])
	assert(recovery["recovered"].size() == 3 and recovery["lost"].size() == 1)
	assert(recovery["recovered"].any(func(item: Dictionary) -> bool: return item["uid"] == 9100))
	assert(recovery["lost"].all(func(item: Dictionary) -> bool: return item["quality"] != "orange"))
	assert(dead.equipment.is_empty())
	var second_dead := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2.ZERO)
	second_dead.hp = 0.0
	second_dead.equipment = {
		"weapon": _test_item(9110, "sword", "gray", {}),
		"offhand": _test_item(9111, "shield", "green", {}),
		"armor": _test_item(9112, "armor", "blue", {}),
		"amulet": _test_item(9113, "amulet", "purple", {})
	}
	recovery = _loot.recover_from_dead([second_dead])
	assert(recovery["recovered"].size() == 2 and recovery["lost"].size() == 2)
	var capped_roster := [{"id": "guardian", "equipment": {"amulet": _test_item(9200, "amulet", "orange", {"loot_quantity": 9.0, "loot_quality": 9.0, "sale_value": 9.0})}}]
	var capped := _loot.army_bonuses_from_roster(capped_roster)
	var caps: Dictionary = BalanceData.get_data()["loot"]["caps"]
	assert(is_equal_approx(float(capped["quantity"]), float(caps["quantity"])))
	assert(is_equal_approx(float(capped["quality"]), float(caps["quality"])))
	assert(is_equal_approx(float(capped["sale"]), float(caps["sale"])))
	var wounded := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2.ZERO)
	wounded.hp = 20.0
	RunState.backpack.clear()
	var healing_report := _loot.resolve_after_battle([wounded], [])
	assert(is_equal_approx(wounded.hp, wounded.data.max_hp))
	assert(int(healing_report["healed"]) == 1)
	assert(is_equal_approx(float(_army_save.snapshot([wounded])[0]["hp"]), wounded.data.max_hp))
	_special_loot_self_check()
	_advanced_specials_self_check()
	_check_legendary_save()
	RunState.start_run(777)
	RunState.normalize_army()
	RunState.backpack = [_test_item(9300, "sword", "orange", {"damage_pct": 0.5})]
	RunState.pending_loot = [9300]
	RunState.loot_report = {"drops": RunState.backpack.duplicate(true), "recovered": [], "lost": [], "units": []}
	var loot_screen: Node = load("res://scenes/screens/loot_screen.tscn").instantiate()
	root.add_child(loot_screen)
	assert(loot_screen.get_child_count() > 0)
	loot_screen._select_item(9300)
	assert(loot_screen._selected_uid == 9300)
	assert(_inventory.equip(0, 9300)["success"])
	loot_screen._refresh()
	var buttons := loot_screen.find_children("*", "Button", true, false)
	var equipped_tooltips := buttons.filter(func(button: Button) -> bool: return button.tooltip_text.contains("Рассечение"))
	assert(not equipped_tooltips.is_empty())
	loot_screen.queue_free()

func _magic_self_check() -> void:
	RunState.start_run(8801)
	var magic := MagicSystem.new()
	assert(magic.offers.size() == 4)
	assert(magic.offers.filter(func(offer: Dictionary) -> bool: return MagicSystem.spell_data(offer["spell"])["type"] == "passive").size() == 2)
	assert(magic.offers.filter(func(offer: Dictionary) -> bool: return MagicSystem.spell_data(offer["spell"])["type"] == "instant").size() == 1)
	assert(magic.offers.filter(func(offer: Dictionary) -> bool: return MagicSystem.spell_data(offer["spell"])["type"] == "target").size() == 1)
	assert(not BalanceData.get_data()["spells"].has("unit_limit"))
	assert(not BalanceData.get_data()["spells"].has("card_counting"))
	assert(not BalanceData.get_data()["spells"].has("clone"))
	RunState.gold = 1000
	var gold_before: int = RunState.gold
	var purchase := magic.buy_offer(0)
	assert(purchase["success"] and RunState.spell_hand.size() == 1)
	assert(RunState.gold == gold_before - int(magic.offers[0]["price"]))
	assert(not magic.buy_offer(0)["success"])
	RunState.spell_hand = [{"uid": 1, "id": "xp_2"}, {"uid": 2, "id": "rage"}]
	magic.finish_wave()
	assert(RunState.spell_hand.size() == 1 and RunState.spell_hand[0]["id"] == "rage")
	RunState.spell_hand = [{"uid": 1, "id": "xp_2"}, {"uid": 2, "id": "rage"}, {"uid": 3, "id": "burst"}, {"uid": 4, "id": "wall"}, {"uid": 5, "id": "heal_area"}]
	assert(not magic.buy_offer(1)["success"])
	var lifecycle_battle := _spell_battle()
	assert(magic.use_spell(1, lifecycle_battle)["success"])
	assert(RunState.spell_hand.size() == 5 and RunState.spell_hand[1]["used"])
	assert(not magic.use_spell(1, lifecycle_battle)["success"])
	magic.finish_wave()
	assert(RunState.spell_hand.size() == 3)
	assert(RunState.spell_hand.all(func(entry: Dictionary) -> bool: return entry["id"] in ["burst", "wall", "heal_area"]))
	RunState.spell_hand.clear()

	var experience_buff := _spell_battle()
	experience_buff.apply_passive(MagicSystem.spell_data("xp_2"))
	var experience_base := _spell_battle()
	experience_buff._grant_experience(100.0)
	experience_base._grant_experience(100.0)
	assert(is_equal_approx(experience_buff.allies[0].experience, experience_base.allies[0].experience * 2.0))
	var healing_buff := _spell_battle()
	healing_buff.apply_passive(MagicSystem.spell_data("healing_2"))
	healing_buff.allies[0].hp = 30.0
	assert(healing_buff._try_heal(healing_buff.allies[2]))
	assert(is_equal_approx(healing_buff.allies[0].hp, 46.0))
	var armor_buff := _spell_battle()
	armor_buff.apply_passive(MagicSystem.spell_data("armor_2"))
	assert(is_equal_approx(armor_buff._effective_armor(armor_buff.allies[0]), 0.16))
	var haste_buff := _spell_battle()
	haste_buff.apply_passive(MagicSystem.spell_data("haste_2"))
	assert(is_equal_approx(haste_buff._attack_rate(haste_buff.allies[0]), haste_buff.allies[0].data.attacks_per_second * 1.4))
	var critical_buff := _spell_battle()
	critical_buff.apply_passive(MagicSystem.spell_data("crit_3"))
	assert(is_equal_approx(float(critical_buff._spell_modifiers["crit_chance"]), 0.45))

	var summoned_battle := _spell_battle()
	assert(summoned_battle.cast_spell(MagicSystem.spell_data("summon_3"), Vector2.ZERO)["success"])
	assert(summoned_battle.allies.size() == 6 and summoned_battle.units.size() == 8)
	var lightning_battle := _spell_battle()
	var health_before := _total_health(lightning_battle.units)
	assert(lightning_battle.cast_spell(MagicSystem.spell_data("lightning"), Vector2.ZERO)["success"])
	assert(_total_health(lightning_battle.units) < health_before)
	var rage_battle := _spell_battle()
	var base_rate: float = rage_battle._attack_rate(rage_battle.allies[0])
	rage_battle.cast_spell(MagicSystem.spell_data("rage"), Vector2.ZERO)
	assert(rage_battle._attack_rate(rage_battle.allies[0]) > base_rate)
	assert(rage_battle._movement_rate(rage_battle.allies[0]) > rage_battle.allies[0].data.speed)
	var revive_battle := _spell_battle()
	revive_battle.allies[0].hp = 0.0
	assert(revive_battle.cast_spell(MagicSystem.spell_data("revive_1"), Vector2.ZERO)["success"])
	assert(revive_battle.allies[0].is_alive())
	var empty_revive := _spell_battle()
	assert(not empty_revive.cast_spell(MagicSystem.spell_data("revive_1"), Vector2.ZERO)["success"])
	var polymorph_battle := _spell_battle()
	var original_data: UnitData = polymorph_battle.enemies[0].data
	polymorph_battle.cast_spell(MagicSystem.spell_data("polymorph"), Vector2.ZERO)
	assert(polymorph_battle.enemies[0].data.id == "swarmer")
	polymorph_battle._process_spell_effects(5.1)
	assert(polymorph_battle.enemies[0].data == original_data)
	var boss := UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(700, 170))
	var boss_battle := BattleSystem.new()
	boss_battle.setup(_summons.create_allies(["guardian"]), [boss])
	var boss_data: UnitData = boss.data
	var boss_hp_ratio := boss.health_ratio()
	boss_battle.cast_spell(MagicSystem.spell_data("polymorph"), Vector2.ZERO)
	assert(boss.data.id == "bruiser" and boss.data.is_boss)
	assert(is_equal_approx(boss.data.damage, boss_data.damage * 0.7))
	assert(is_equal_approx(boss.data.max_hp, roundf(boss_data.max_hp * 0.7)))
	assert(is_equal_approx(boss.data.attacks_per_second, boss_data.attacks_per_second * 0.7))
	assert(is_equal_approx(boss.data.speed, boss_data.speed * 0.7))
	assert(is_equal_approx(float(boss.data.raw["aoe_damage"]), float(boss_data.raw["aoe_damage"]) * 0.7))
	assert(is_equal_approx(boss.health_ratio(), boss_hp_ratio))
	boss_battle._process_spell_effects(5.1)
	assert(boss.data == boss_data and is_equal_approx(boss.data.damage, boss_data.damage))
	var freeze_battle := _spell_battle()
	freeze_battle.cast_spell(MagicSystem.spell_data("freeze_all"), Vector2.ZERO)
	assert(freeze_battle.enemies.all(func(unit: UnitInstance) -> bool: return unit.stun_remaining >= 3.0))
	var shuffle_battle := _spell_battle()
	shuffle_battle.cast_spell(MagicSystem.spell_data("shuffle"), Vector2.ZERO)
	assert(shuffle_battle.enemies.all(func(unit: UnitInstance) -> bool: return unit.position.x >= 500.0 and unit.stun_remaining > 0.0))

	var burst_battle := _spell_battle()
	burst_battle.allies[0].position = Vector2(450, 170)
	burst_battle.enemies[0].position = Vector2(450, 170)
	var ally_hp: float = burst_battle.allies[0].hp
	var enemy_hp: float = burst_battle.enemies[0].hp
	burst_battle.cast_spell(MagicSystem.spell_data("burst"), Vector2(450, 170))
	assert(burst_battle.allies[0].hp < ally_hp and burst_battle.enemies[0].hp < enemy_hp)
	var heal_battle := _spell_battle()
	heal_battle.allies[0].position = Vector2(450, 170)
	heal_battle.enemies[0].position = Vector2(450, 170)
	heal_battle.allies[0].hp = 20.0
	heal_battle.enemies[0].hp = 5.0
	heal_battle.cast_spell(MagicSystem.spell_data("heal_area"), Vector2(450, 170))
	assert(heal_battle.allies[0].hp == 75.0 and heal_battle.enemies[0].hp == 60.0)
	var fire_battle := _spell_battle()
	fire_battle.allies[0].position = Vector2(450, 170)
	fire_battle.enemies[0].position = Vector2(450, 170)
	fire_battle.cast_spell(MagicSystem.spell_data("fire_wall"), Vector2(450, 170))
	health_before = _total_health(fire_battle.units)
	fire_battle._process_spell_effects(0.5)
	assert(_total_health(fire_battle.units) < health_before)
	var wall_battle := _spell_battle()
	var walker: UnitInstance = wall_battle.allies[0]
	walker.position = Vector2(350, 170)
	wall_battle.cast_spell(MagicSystem.spell_data("wall"), Vector2(450, 170))
	for step_index in range(200):
		wall_battle._move_unit(walker, Vector2(600, 170), 4.0)
	assert(walker.position.x > 500.0 and absf(walker.position.y - 170.0) > 1.0)
	var meteor_battle := _spell_battle()
	meteor_battle.cast_spell(MagicSystem.spell_data("meteor"), Vector2(450, 170))
	meteor_battle._process_spell_effects(1.1)
	assert(meteor_battle._delayed_spells.is_empty())
	assert(meteor_battle._zones.any(func(zone: Dictionary) -> bool: return zone["kind"] == "fire"))
	var gravity_battle := _spell_battle()
	var pulled: UnitInstance = gravity_battle.enemies[0]
	pulled.position = Vector2(550, 170)
	gravity_battle.cast_spell(MagicSystem.spell_data("gravity"), Vector2(450, 170))
	var distance_before: float = pulled.position.distance_to(Vector2(450, 170))
	gravity_battle._process_spell_effects(0.5)
	assert(pulled.position.distance_to(Vector2(450, 170)) < distance_before)
	var poison_battle := _spell_battle()
	poison_battle.enemies[0].position = Vector2(450, 170)
	poison_battle.cast_spell(MagicSystem.spell_data("poison"), Vector2(450, 170))
	assert(poison_battle._effective_armor(poison_battle.enemies[0]) < poison_battle.enemies[0].data.armor)
	var dome_battle := _spell_battle()
	var protected: UnitInstance = dome_battle.allies[0]
	protected.position = Vector2(450, 170)
	dome_battle.cast_spell(MagicSystem.spell_data("dome"), Vector2(450, 170))
	var dealt: float = dome_battle._apply_damage(protected, 100.0)
	assert(is_equal_approx(dealt, 55.0))
	var ice_battle := _spell_battle()
	ice_battle.enemies[0].position = Vector2(450, 170)
	ice_battle.cast_spell(MagicSystem.spell_data("ice"), Vector2(450, 170))
	ice_battle._process_spell_effects(0.1)
	assert(ice_battle.enemies[0].stun_remaining > 0.0)

	RunState.start_run(8802)
	RunState.spell_hand = [{"uid": 1, "id": "xp_2"}, {"uid": 2, "id": "rage"}, {"uid": 3, "id": "burst"}]
	var run_screen: Node = load("res://scenes/screens/run_screen.tscn").instantiate()
	root.add_child(run_screen)
	assert(run_screen._spell_hand._cards.size() == 5)
	run_screen._on_bet_selected(0)
	run_screen._start_battle()
	assert(run_screen._battle_active)
	assert(is_equal_approx(float(run_screen._battle._spell_modifiers["experience"]), 2.0))
	var revived_ally: UnitInstance = run_screen._allies[0]
	revived_ally.hp = 0.0
	run_screen._field.sync_units()
	var revived_view: Node = run_screen._field._views[revived_ally.uid]
	revived_view._on_animation_finished()
	assert(revived_view._death_finished and not revived_view.should_be_visible())
	run_screen._battle.cast_spell(MagicSystem.spell_data("revive_1"), Vector2.ZERO)
	run_screen._field.sync_units()
	assert(revived_ally.is_alive() and revived_view.visible)
	assert(not revived_view._dying and not revived_view._death_finished)
	assert(revived_view._sprite.animation == "idle")
	assert(run_screen._spell_hand._cards[0].spell_id == "xp_2" and run_screen._spell_hand._cards[0].text.contains("АВТО"))
	run_screen._on_spell_requested(1)
	assert(RunState.spell_hand.size() == 3 and RunState.spell_hand[1]["used"])
	assert(run_screen._spell_hand._cards[1].text.contains("ИСПОЛЬЗОВАНА") and run_screen._spell_hand._cards[1].disabled)
	assert(run_screen._field._can_drop_data(Vector2.ZERO, {"type": "spell", "hand_index": 2}))
	run_screen._on_spell_dropped(2, Vector2(450, 170))
	assert(RunState.spell_hand.size() == 3 and RunState.spell_hand[2]["used"])
	run_screen._magic.finish_wave()
	assert(RunState.spell_hand.is_empty())
	run_screen.queue_free()
	RunState.start_run(8803)
	RunState.gold = 1000
	var shop_screen: Node = load("res://scenes/screens/shop_screen.tscn").instantiate()
	root.add_child(shop_screen)
	assert(shop_screen._spell_offers_row.get_child_count() == 4)
	assert(shop_screen._hand_row.get_child_count() == 5)
	shop_screen._buy_spell(0)
	assert(RunState.spell_hand.size() == 1)
	assert(MagicSystem.spell_data(str(RunState.spell_hand[0]["id"]))["type"] == "passive")
	shop_screen._buy_spell(2)
	assert(RunState.spell_hand.size() == 2)
	var gold_before_discard: int = RunState.gold
	shop_screen._discard_spell(1)
	assert(RunState.spell_hand.size() == 1 and RunState.gold == gold_before_discard)
	assert(MagicSystem.spell_data(str(RunState.spell_hand[0]["id"]))["type"] == "passive")
	var wave_before: int = RunState.wave
	RunState.advance_wave()
	assert(RunState.wave == wave_before + 1 and RunState.spell_hand.size() == 1, "Купленный пассив должен сохраниться при переходе из магазина в волну")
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
	save.save_path = "user://loot_contract_test.json"
	if FileAccess.file_exists(save.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save.save_path))
	var legendary := _test_item(9250, "sword", "orange", {})
	var ordinary := _test_item(9251, "armor", "blue", {})
	var stored_gray := _test_item(9252, "amulet", "gray", {})
	var stored_legendary := _test_item(9253, "amulet", "orange", {})
	var roster := [{"id": "guardian", "hp": 100.0, "level": 1, "experience": 0.0, "equipment": {"weapon": legendary, "armor": ordinary}}]
	save.save_roster(roster, 3, [stored_gray, stored_legendary], 20, 2)
	save.reset_progress()
	assert(save.load_army().is_empty())
	var backpack := save.load_backpack()
	assert(backpack.size() == 2)
	assert(backpack.any(func(item: Dictionary) -> bool: return item["uid"] == 9250))
	assert(backpack.any(func(item: Dictionary) -> bool: return item["uid"] == 9253))
	assert(backpack.all(func(item: Dictionary) -> bool: return item["uid"] != 9251 and item["uid"] != 9252))
	assert(save.load_next_item_uid() == 20 and save.load_legendary_pity() == 2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save.save_path))

func _test_item(uid: int, type_id: String, quality: String, stats: Dictionary) -> Dictionary:
	return ItemInstance.new({"uid": uid, "type_id": type_id, "quality": quality, "item_level": 1, "stats": stats}).to_dict()


func _show_magic_preview() -> void:
	RunState.start_run(2026)
	RunState.spell_hand = [{"uid": 1, "id": "xp_2"}, {"uid": 2, "id": "rage"}, {"uid": 3, "id": "wall"}, {"uid": 4, "id": "meteor"}, {"uid": 5, "id": "heal_area"}]
	var run_screen: Node = load("res://scenes/screens/run_screen.tscn").instantiate()
	root.add_child(run_screen)
	run_screen._on_bet_selected(0)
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
	assert(ItemInstance.new(_test_item(9500, "sword", "blue", {})).special_id().is_empty())
	assert(ItemInstance.new(_test_item(9501, "sword", "purple", {})).special_id() == "cleave")
	assert(ItemInstance.new(_test_item(9502, "staff", "orange", {})).special_id() == "double_heal")
	var healer := UnitInstance.new(UnitData.new("healer", "ally"), Vector2(100, 100))
	healer.set_equipment({"weapon": _test_item(9503, "staff", "purple", {"healing_pct": 0.5})})
	var wounded_guardian := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2(150, 100))
	var wounded_archer := UnitInstance.new(UnitData.new("archer", "ally"), Vector2(100, 150))
	wounded_guardian.hp = 50.0
	wounded_archer.hp = 10.0
	var healing_battle := BattleSystem.new()
	healing_battle.setup([healer, wounded_guardian, wounded_archer], [UnitInstance.new(UnitData.new("swarmer", "enemy"), Vector2(700, 100))])
	assert(healing_battle._try_heal(healer))
	assert(wounded_guardian.hp > 50.0 and wounded_archer.hp > 10.0)
	var swordsman := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2(300, 100))
	swordsman.set_equipment({"weapon": _test_item(9504, "sword", "purple", {})})
	var first_target := UnitInstance.new(UnitData.new("armored", "enemy"), Vector2(340, 100))
	var cleave_target := UnitInstance.new(UnitData.new("armored", "enemy"), Vector2(370, 100))
	var cleave_battle := BattleSystem.new()
	cleave_battle.setup([swordsman], [first_target, cleave_target])
	cleave_battle._try_attack(swordsman, first_target)
	assert(cleave_target.hp < cleave_target.data.max_hp)
	var mace_guardian := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2(300, 100))
	mace_guardian.set_equipment({"weapon": _test_item(9505, "mace", "purple", {})})
	mace_guardian.attacks_made = 3
	var stunned_target := UnitInstance.new(UnitData.new("swarmer", "enemy"), Vector2(340, 100))
	var stun_battle := BattleSystem.new()
	stun_battle.setup([mace_guardian], [stunned_target])
	stun_battle._try_attack(mace_guardian, stunned_target)
	assert(stunned_target.stun_remaining > 0.0)
	stun_battle.step(0.1)
	assert(is_equal_approx(stunned_target.cooldown, 0.0))
	var visible_guardian := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2(300, 100))
	var hidden_archer := UnitInstance.new(UnitData.new("archer", "ally"), Vector2(100, 100))
	hidden_archer.set_equipment({"amulet": _test_item(9506, "amulet", "purple", {})})
	var attacker := UnitInstance.new(UnitData.new("swarmer", "enemy"), Vector2(700, 100))
	var hidden_battle := BattleSystem.new()
	hidden_battle.setup([visible_guardian, hidden_archer], [attacker])
	assert(hidden_battle._select_target(attacker, hidden_battle.allies) == visible_guardian)
	visible_guardian.hp = 0.0
	assert(hidden_battle._select_target(attacker, hidden_battle._alive(hidden_battle.allies)) == hidden_archer)
	var first_run_unit := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2.ZERO)
	var second_run_unit := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2.ZERO)
	var experience_battle := BattleSystem.new()
	RunState.run_number = 1
	experience_battle.allies = [first_run_unit]
	experience_battle._grant_experience(100.0)
	RunState.run_number = 2
	experience_battle.allies = [second_run_unit]
	experience_battle._grant_experience(100.0)
	assert(first_run_unit.experience > second_run_unit.experience)
	assert(is_equal_approx(second_run_unit.experience, first_run_unit.experience * 0.75))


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

func _guardian_specials_self_check() -> void:
	var thorn := _special_unit("guardian", "sword", "retribution", Vector2(300, 100))
	var melee_enemy := UnitInstance.new(UnitData.new("swarmer", "enemy"), Vector2(335, 100))
	var battle := BattleSystem.new()
	battle.setup([thorn], [melee_enemy])
	battle._try_attack(melee_enemy, thorn)
	assert(melee_enemy.hp < melee_enemy.data.max_hp)
	var taunter := _special_unit("guardian", "shield", "taunt", Vector2(300, 100))
	var archer := UnitInstance.new(UnitData.new("archer", "ally"), Vector2(100, 100))
	melee_enemy = UnitInstance.new(UnitData.new("swarmer", "enemy"), Vector2(350, 100))
	battle = BattleSystem.new()
	battle.setup([taunter, archer], [melee_enemy])
	battle._process_ally_special(taunter)
	assert(melee_enemy.taunted_uid == taunter.uid)
	assert(battle._select_target(melee_enemy, battle.allies) == taunter)
	var bastion := _special_unit("guardian", "shield", "bastion", Vector2(300, 100))
	var first_ally := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2(250, 100))
	var second_ally := UnitInstance.new(UnitData.new("archer", "ally"), Vector2(200, 100))
	battle = BattleSystem.new()
	battle.setup([bastion, first_ally, second_ally], [UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(700, 100))])
	assert(first_ally.shield_hp > 0.0 and second_ally.shield_hp > 0.0)
	var last_stand := _special_unit("guardian", "armor", "last_stand", Vector2(300, 100))
	last_stand.hp = 10.0
	battle = BattleSystem.new()
	battle.setup([last_stand], [UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(700, 100))])
	battle._apply_damage(last_stand, 999.0)
	assert(is_equal_approx(last_stand.hp, 1.0) and last_stand.invulnerable_remaining > 0.0)
	assert(is_equal_approx(battle._apply_damage(last_stand, 999.0), 0.0))
	var sunderer := _special_unit("guardian", "sword", "sunder", Vector2(300, 100))
	var armored := UnitInstance.new(UnitData.new("armored", "enemy"), Vector2(340, 100))
	battle = BattleSystem.new()
	battle.setup([sunderer], [armored])
	battle._try_attack(sunderer, armored)
	assert(armored.sunder_stacks == 1 and battle._effective_armor(armored) < armored.data.armor)
	var wall := _special_unit("guardian", "shield", "living_wall", Vector2(300, 100))
	var protected := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2(250, 100))
	battle = BattleSystem.new()
	battle.setup([wall, protected], [UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(700, 100))])
	battle._apply_damage(protected, 50.0)
	assert(is_equal_approx(protected.hp, 100.0))

func _archer_specials_self_check() -> void:
	var piercing := _special_unit("archer", "bow", "piercing", Vector2(100, 100))
	var targets: Array = []
	for x in [340.0, 370.0, 400.0]:
		targets.append(UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(x, 100)))
	var battle := BattleSystem.new()
	battle.setup([piercing], targets)
	battle._try_attack(piercing, targets[0])
	assert(targets[1].hp < targets[1].data.max_hp and targets[2].hp < targets[2].data.max_hp)
	var marker := _special_unit("archer", "bow", "hunter_mark", Vector2(100, 100))
	marker.attacks_made = 3
	var marked_target := UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(340, 100))
	battle = BattleSystem.new()
	battle.setup([marker], [marked_target])
	battle._try_attack(marker, marked_target)
	assert(marked_target.marked_remaining > 0.0)
	var volley := _special_unit("archer", "crossbow", "volley", Vector2(100, 100))
	var cluster: Array = []
	for x in [340.0, 360.0, 380.0]:
		cluster.append(UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(x, 100)))
	battle = BattleSystem.new()
	battle.setup([volley], cluster)
	battle._process_ally_special(volley)
	assert(cluster.all(func(unit: UnitInstance) -> bool: return unit.hp < unit.data.max_hp))
	var executioner := _special_unit("archer", "bow", "execute", Vector2(100, 100))
	var weak_enemy := UnitInstance.new(UnitData.new("swarmer", "enemy"), Vector2(340, 100))
	weak_enemy.hp = 4.0
	battle = BattleSystem.new()
	battle.setup([executioner], [weak_enemy])
	battle._try_attack(executioner, weak_enemy)
	assert(not weak_enemy.is_alive())
	var kinetic := _special_unit("archer", "bow", "knockback", Vector2(100, 100))
	var knocked := UnitInstance.new(UnitData.new("swarmer", "enemy"), Vector2(340, 100))
	kinetic.face_point(knocked.position)
	battle = BattleSystem.new()
	battle.setup([kinetic], [knocked])
	battle._try_attack(kinetic, knocked)
	assert(knocked.position.x > 340.0 and knocked.cooldown >= 1.0)


func _healer_specials_self_check() -> void:
	var reviver := _special_unit("healer", "staff", "revive", Vector2(100, 100))
	var fallen := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2(250, 100))
	var battle := BattleSystem.new()
	battle.setup([reviver, fallen], [UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(700, 100))])
	battle._apply_damage(fallen, 999.0)
	assert(fallen.revive_remaining > 0.0)
	battle.step(2.0)
	assert(fallen.is_alive() and fallen.hp > 0.0)
	var cleanser := _special_unit("healer", "staff", "cleanse", Vector2(100, 100))
	var debuffed := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2(200, 100))
	debuffed.hp = 50.0
	debuffed.stun_remaining = 1.0
	debuffed.marked_remaining = 4.0
	debuffed.sunder_stacks = 3
	battle = BattleSystem.new()
	battle.setup([cleanser, debuffed], [UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(700, 100))])
	battle._try_heal(cleanser)
	assert(debuffed.stun_remaining == 0.0 and debuffed.marked_remaining == 0.0 and debuffed.sunder_stacks == 0)
	assert(debuffed.control_immune_remaining > 0.0)
	var linker := _special_unit("healer", "totem", "life_link", Vector2(100, 100))
	var first := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2(200, 100))
	var second := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2(250, 100))
	first.hp = 50.0
	second.hp = 70.0
	battle = BattleSystem.new()
	battle.setup([linker, first, second], [UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(700, 100))])
	battle._process_ally_special(linker)
	assert(first.link_partner_uid == second.uid and second.link_partner_uid == first.uid)
	battle._apply_damage(first, 40.0)
	assert(first.hp > 10.0 and second.hp < 70.0)
	var ring := _special_unit("healer", "staff", "healing_ring", Vector2(100, 100))
	var ring_target := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2(200, 100))
	ring_target.hp = 50.0
	battle = BattleSystem.new()
	battle.setup([ring, ring_target], [UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(700, 100))])
	battle._process_ally_special(ring)
	assert(ring_target.hp > 50.0 and ring_target.haste_remaining > 0.0)
	var prayer := _special_unit("healer", "staff", "last_prayer", Vector2(100, 100))
	var prayer_target := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2(200, 100))
	prayer_target.hp = 50.0
	battle = BattleSystem.new()
	battle.setup([prayer, prayer_target], [UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(700, 100))])
	battle._apply_damage(prayer, 999.0)
	assert(prayer_target.hp > 50.0 and prayer_target.shield_hp > 0.0)

func _universal_specials_self_check() -> void:
	var charge := _special_unit("guardian", "armor", "death_charge", Vector2(300, 100))
	var nearby := UnitInstance.new(UnitData.new("swarmer", "enemy"), Vector2(340, 100))
	var battle := BattleSystem.new()
	battle.setup([charge], [nearby])
	battle._apply_damage(charge, 999.0)
	assert(not nearby.is_alive())
	var trance := _special_unit("guardian", "armor", "battle_trance", Vector2(300, 100))
	trance.hp = 40.0
	var trance_target := UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(340, 100))
	battle = BattleSystem.new()
	battle.setup([trance], [trance_target])
	assert(battle._attack_rate(trance) > trance.data.attacks_per_second)
	battle._try_attack(trance, trance_target)
	assert(trance.hp > 40.0)
	var rift_unit := _special_unit("guardian", "armor", "rift", Vector2(300, 100))
	rift_unit.attacks_made = 4
	var rift_target := UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(340, 100))
	battle = BattleSystem.new()
	battle.setup([rift_unit], [rift_target])
	battle._try_attack(rift_unit, rift_target)
	assert(battle.rifts.size() == 1 and battle._inside_rift(rift_target))
	assert(battle._movement_rate(rift_target) < rift_target.data.speed)
	var echo := _special_unit("guardian", "armor", "echo", Vector2(300, 100))
	echo.attacks_made = 4
	var echo_target := UnitInstance.new(UnitData.new("bruiser", "enemy"), Vector2(340, 100))
	battle = BattleSystem.new()
	battle.setup([echo], [echo_target])
	battle._try_attack(echo, echo_target)
	assert(is_equal_approx(echo_target.data.max_hp - echo_target.hp, echo.data.damage * 1.5))

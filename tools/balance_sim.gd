extends SceneTree

var RunState: Node
var RNG: Node
var EventBus: Node
var _runs: int = 1000
var _campaigns: int = 0
var _campaign_runs: int = 10
var _no_spins_from: int = 6
var _reel := ReelSystem.new()
var _summons := SummonSystem.new()
var _waves := WaveSystem.new()
var _bets := BetSystem.new()
var _army_save := ArmySaveSystem.new()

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
	print("Проверка контрактов...")
	_self_check()
	print("OK. Прогонов на стратегию: %d" % _runs)
	var report := {"runs_per_strategy": _runs, "run_number": 1, "strategies": {}}
	for strategy in ["x1", "x3", "random"]:
		var started := Time.get_ticks_msec()
		var strategy_report := _simulate_strategy(strategy)
		strategy_report.erase("final_army")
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

func _simulate_strategy(strategy: String, run_number: int = 1, inherited_army: Array = [], spin_limit: int = -1, fixed_seed: int = 0, log_details: bool = true) -> Dictionary:
	var wave_stats: Array = []
	for index in range(10):
		wave_stats.append({"attempts": 0, "wins": 0, "gold_total": 0, "battle_seconds": 0.0, "units_lost": 0})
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
			var battle := BattleSystem.new()
			battle.record_events = false
			var result := battle.simulate(allies, _waves.create_enemies(wave, RunState.run_number), RunState.damage_bonus)
			if log_details and _runs == 1:
				print("      бой завершён: %.1f сек" % result.duration)
			RunState.spins_left = 0
			RunState.army_roster = _army_save.snapshot(allies)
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
		"final_army": RunState.army_roster
	}

func _simulate_campaign(strategy: String) -> Dictionary:
	var run_stats: Array = []
	for run_number in range(_campaign_runs):
		run_stats.append({"attempts": 0, "wins": 0, "battles": 0, "units_lost": 0, "army_total": 0, "level_total": 0})
	for campaign_index in range(_campaigns):
		var army: Array = []
		for run_number in range(1, _campaign_runs + 1):
			var spin_limit := -1 if run_number < _no_spins_from else 0
			var result := _simulate_strategy(strategy, run_number, army, spin_limit, campaign_index * _campaign_runs + run_number, false)
			army = result["final_army"]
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
			"losses_per_battle": float(entry["units_lost"]) / attempts if attempts > 0 else 0.0
		})
	return result

func _print_summary(strategy: String, data: Dictionary) -> void:
	print("\n=== %s ===" % strategy)
	print("Побед в забеге: %.1f%% | средняя волна: %.2f | оценка длины: %.2f мин" % [data["run_win_rate"] * 100, data["average_reached_wave"], data["average_estimated_minutes"]])
	print("Распределение: %s" % JSON.stringify(data["reached_wave_distribution"]))
	for wave in data["waves"]:
		if int(wave["attempts"]) > 0:
			print("Волна %2d: побед %5.1f%% | золото %6.1f | бой %4.1f сек | потерь %.2f | попыток %d" % [wave["wave"], wave["win_rate"] * 100, wave["average_gold"], wave["average_battle_seconds"], wave["losses_per_battle"], wave["attempts"]])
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
	assert(duel.duration < float(BalanceData.get_data()["battle"]["max_seconds"]), "Страж и Броневик должны сблизиться и завершить дуэль")
	assert(duel.log.filter(func(event: Dictionary) -> bool: return event["kind"] == "attack").size() >= 2)
	var leveled: UnitInstance = _summons.create_allies(["guardian"])[0]
	leveled.hp = 50
	var old_damage: float = leveled.data.damage
	assert(leveled.gain_experience(float(leveled.experience_required()) / float(BalanceData.get_data()["progression"]["xp_gain_multiplier"])) == 1)
	assert(leveled.level == 2 and leveled.hp == leveled.data.max_hp and leveled.data.damage > old_damage)
	var packed := _summons.create_allies(["guardian", "guardian"])
	packed[1].position = packed[0].position
	var separation_battle := BattleSystem.new()
	separation_battle.setup(packed, _waves.create_enemies(1))
	separation_battle.step(0.1)
	assert(packed[0].position.distance_to(packed[1].position) >= float(BalanceData.get_data()["battle"]["collision_radius"]) * 2.0 - 0.1)
	assert(packed[0].attack_direction >= 0 and packed[0].attack_direction < 8)
	var base_enemies := _waves.create_enemies(1, 1)
	var scaled_enemies := _waves.create_enemies(1, 5)
	var scaling: Dictionary = BalanceData.get_data()["run_scaling"]
	var multiplier := int(scaling["enemy_count_multiplier"])
	var extra := mini(int(scaling["max_extra_enemies"]), 4 * int(scaling["extra_enemies_per_run"]))
	var base_ranged := roundi(float(3 * multiplier) * float(BalanceData.get_data()["battle"]["ranged_enemy_ratio"]))
	var scaled_ranged := roundi(float((3 + extra) * multiplier) * float(BalanceData.get_data()["battle"]["ranged_enemy_ratio"]))
	assert(base_enemies.size() == 3 * multiplier + base_ranged and scaled_enemies.size() == (3 + extra) * multiplier + scaled_ranged)
	assert(scaled_enemies[0].level == 13 and scaled_enemies[0].data.max_hp > base_enemies[0].data.max_hp)
	assert(base_enemies.filter(func(unit: UnitInstance) -> bool: return unit.data.id == "enemy_archer").size() == base_ranged)
	assert(scaled_enemies.filter(func(unit: UnitInstance) -> bool: return unit.data.id == "enemy_archer").size() == scaled_ranged)
	var boss_one: UnitInstance = _waves.create_enemies(5, 1).filter(func(unit: UnitInstance) -> bool: return unit.data.is_boss)[0]
	var boss_two: UnitInstance = _waves.create_enemies(5, 2).filter(func(unit: UnitInstance) -> bool: return unit.data.is_boss)[0]
	var final_boss: UnitInstance = _waves.create_enemies(10, 5).filter(func(unit: UnitInstance) -> bool: return unit.data.is_boss)[0]
	assert(boss_one.data.id == "bruiser" and boss_two.data.id == "ravager" and final_boss.data.id == "casino_king")
	assert(boss_one.data.id != boss_two.data.id and final_boss.data.is_boss)
	var formation := _summons.create_allies(["guardian", "archer"])
	formation[1].position.x = formation[0].position.x + 10.0
	var formation_battle := BattleSystem.new()
	formation_battle.setup(formation, [UnitInstance.new(UnitData.new("swarmer", "enemy"), Vector2(850, 170))])
	for step_index in range(10):
		formation_battle.step(0.1)
	assert(formation[1].position.x <= formation[0].position.x - 25.0, "Стрелок должен держаться за Стражом")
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
	var balance_screen: Node = load("res://scenes/screens/balance_screen.tscn").instantiate()
	root.add_child(balance_screen)
	assert(balance_screen.get_child_count() > 0)
	balance_screen.queue_free()
	assert(not JSON.stringify(RunState.serialize()).is_empty())

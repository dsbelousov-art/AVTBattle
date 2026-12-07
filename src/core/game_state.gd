extends Node

var meta_save := ArmySaveSystem.new()
var _session_started: bool = false
var _highest_run_number: int = 0
var _configured_seed: int = 0

func show_balance(requested_seed: int = 0) -> void:
	_configured_seed = requested_seed
	_change_scene("res://scenes/screens/balance_screen.tscn")

func start_configured_run() -> void:
	start_new_run(_configured_seed)

func show_run() -> void:
	_change_scene("res://scenes/screens/run_screen.tscn")

func show_shop() -> void:
	_change_scene("res://scenes/screens/shop_screen.tscn")

func show_loot(manage_from_run: bool = false) -> void:
	RunState.loot_return = "run" if manage_from_run else "result"
	_change_scene("res://scenes/screens/loot_screen.tscn")

func show_game_over() -> void:
	_change_scene("res://scenes/screens/game_over_screen.tscn")

func save_progress() -> void:
	meta_save.save_roster(RunState.army_roster, RunState.run_number, RunState.backpack, RunState.next_item_uid, RunState.legendary_pity)

func start_new_run(requested_seed: int = 0) -> void:
	var campaign_complete := RunState.finished and RunState.won and RunState.run_number >= int(BalanceData.get_data()["campaign"]["max_runs"])
	if (RunState.finished and not RunState.won) or campaign_complete:
		_session_started = false
		_highest_run_number = 0
	var next_run: int = 1
	var inherited: Array = BalanceData.get_data()["run"]["starting_army"].duplicate()
	if _session_started:
		next_run = meta_save.begin_run()
		inherited.append_array(meta_save.load_army())
	else:
		_session_started = true
		meta_save.reset_progress()
		inherited = BalanceData.get_data()["run"]["starting_army"].duplicate()
	RunState.start_run(requested_seed)
	next_run = maxi(next_run, _highest_run_number + 1)
	_highest_run_number = next_run
	RunState.run_number = next_run
	RunState.inherited_army = inherited
	RunState.army_roster = inherited.duplicate(true)
	RunState.backpack = meta_save.load_backpack()
	RunState.next_item_uid = meta_save.load_next_item_uid()
	RunState.legendary_pity = meta_save.load_legendary_pity()
	RunState.normalize_army()
	show_run()

func _change_scene(path: String) -> void:
	get_tree().call_deferred("change_scene_to_file", path)

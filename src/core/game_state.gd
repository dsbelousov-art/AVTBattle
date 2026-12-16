extends Node

var meta_save := ArmySaveSystem.new()
var _configured_seed: int = 0

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or event.keycode != KEY_F11:
		return
	var window := get_window()
	var fullscreen := window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	window.mode = Window.MODE_WINDOWED if fullscreen else Window.MODE_FULLSCREEN
	window.set_input_as_handled()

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

func show_meta() -> void:
	_change_scene("res://scenes/screens/meta_screen.tscn")

func save_progress() -> void:
	meta_save.save_roster(RunState.army_roster, RunState.run_number, RunState.backpack, RunState.next_item_uid, RunState.legendary_pity)

func start_new_run(requested_seed: int = 0) -> void:
	meta_save.reset_progress()
	RunState.start_run(requested_seed)
	RunState.run_number = 1
	RunState.inherited_army = []
	RunState.army_roster = BalanceData.get_data()["run"]["starting_army"].duplicate()
	RunState.normalize_army()
	RunState.apply_meta(meta_save.load_meta())
	show_run()

func reset_meta() -> bool:
	var success := meta_save.reset_meta()
	RunState.campaign_deposited = false
	RunState.treasury_earned = 0
	return success

func finish_campaign() -> void:
	RunState.freeze_campaign_clock()
	if not RunState.campaign_deposited:
		var deposited := RunState.campaign_treasury_amount()
		RunState.treasury_earned = deposited
		RunState.campaign_deposited = true
		meta_save.deposit_to_treasury(deposited, RunState.won, RunState.wave)
		RunState.gold = 0
		Services.events().gold_changed.emit(0)
		RunState.army_roster = []
		RunState.backpack = []
		RunState.pending_loot.clear()
		meta_save.save_roster([], 1, [], 1, 0)
	show_game_over()

func _change_scene(path: String) -> void:
	get_tree().call_deferred("change_scene_to_file", path)

extends Control

const ReelGridScene := preload("res://scenes/components/reel_grid.tscn")
const HudScene := preload("res://scenes/components/hud.tscn")
const BetPanelScene := preload("res://scenes/components/bet_panel.tscn")
const BattleFieldScene := preload("res://scenes/components/battle_field.tscn")

var _reel_system := ReelSystem.new()
var _summon_system := SummonSystem.new()
var _wave_system := WaveSystem.new()
var _bet_system := BetSystem.new()
var _army_save := ArmySaveSystem.new()
var _hud: PanelContainer
var _bet_panel: PanelContainer
var _reel_grid: Control
var _field: Control
var _spin_button: Button
var _fight_button: Button
var _reroll_buttons: Array = []
var _continue_button: Button
var _spins_label: Label
var _event_label: Label
var _allies: Array = []
var _enemies: Array = []
var _pending_result: SpinResult
var _is_reroll: bool = false
var _reroll_new_lines: Array = []
var _battle: BattleSystem
var _battle_result: BattleResult
var _battle_active: bool = false
var _accumulator: float = 0.0
var _phase: String = "bet"
var _events: Array = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_allies = _summon_system.create_allies(RunState.army_roster)
	_enemies = _wave_system.create_enemies(RunState.wave, RunState.run_number)
	_field.set_units(_allies, _enemies)
	_field.show_message("Сделайте ставку, затем соберите армию за 3 спина")
	_update_scout()
	_refresh_controls()
	_add_log("Разведка завершена. Выберите риск — состав врагов уже известен.")
	if not _allies.is_empty():
		var source := "Перешли с прошлой волны"
		if RunState.run_number == 1 and RunState.history.is_empty():
			source = "Стартовый отряд"
		elif RunState.wave == 1 and RunState.history.is_empty():
			source = "Наследие прошлого забега"
		_add_log("%s: %d бойцов." % [source, _allies.size()])

func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = UITheme.BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	margin.add_child(page)
	_hud = HudScene.instantiate()
	page.add_child(_hud)
	var main := HBoxContainer.new()
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 14)
	page.add_child(main)
	var slot_panel := UITheme.panel(main)
	slot_panel.custom_minimum_size.x = 408
	var slot_content := VBoxContainer.new()
	slot_content.add_theme_constant_override("separation", 10)
	slot_panel.add_child(slot_content)
	var slot_header := HBoxContainer.new()
	slot_content.add_child(slot_header)
	var title := UITheme.label("БАРАБАН-КОНСТРУКТОР", 16, UITheme.GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot_header.add_child(title)
	_spins_label = UITheme.label("", 13, UITheme.MUTED)
	slot_header.add_child(_spins_label)
	_reel_grid = ReelGridScene.instantiate()
	_reel_grid.spin_finished.connect(_on_spin_finished)
	slot_content.add_child(_reel_grid)
	var reroll_hint := UITheme.label("ДОКРУТКА КОЛОНКИ  •  1 РАЗ ЗА ВОЛНУ", 11, UITheme.MUTED)
	reroll_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slot_content.add_child(reroll_hint)
	var reroll_row := HBoxContainer.new()
	reroll_row.add_theme_constant_override("separation", 7)
	slot_content.add_child(reroll_row)
	for column in range(3):
		var reroll := UITheme.button("↻  %d" % (column + 1), UITheme.BLUE)
		reroll.custom_minimum_size.y = 38
		reroll.add_theme_font_size_override("font_size", 14)
		reroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		reroll.pressed.connect(_on_reroll.bind(column))
		reroll_row.add_child(reroll)
		_reroll_buttons.append(reroll)
	var lines_hint := UITheme.label("8 линий: 3 горизонтали + 3 вертикали + 2 диагонали\nОдинаковый символ на линии активирует эффект", 12, UITheme.MUTED)
	lines_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slot_content.add_child(lines_hint)
	_spin_button = UITheme.button("КРУТИТЬ БАРАБАН", UITheme.GOLD)
	_spin_button.pressed.connect(_on_spin)
	slot_content.add_child(_spin_button)
	_fight_button = UITheme.button("В БОЙ ДОСРОЧНО  •  остаток спинов сгорает", UITheme.BLUE)
	_fight_button.add_theme_font_size_override("font_size", 13)
	_fight_button.pressed.connect(_start_battle)
	slot_content.add_child(_fight_button)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	main.add_child(right)
	var scout := UITheme.panel(right)
	scout.name = "Scout"
	var scout_content := VBoxContainer.new()
	scout.add_child(scout_content)
	var scout_title := UITheme.label("РАЗВЕДКА  •  ПРОТИВНИК ИЗВЕСТЕН ДО СТАВКИ", 13, UITheme.RED)
	scout_content.add_child(scout_title)
	var scout_text := UITheme.label("", 15)
	scout_text.name = "Text"
	scout_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	scout_content.add_child(scout_text)
	var scout_special := UITheme.label("", 12, UITheme.MUTED)
	scout_special.name = "Special"
	scout_special.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	scout_content.add_child(scout_special)
	_field = BattleFieldScene.instantiate()
	right.add_child(_field)
	_bet_panel = BetPanelScene.instantiate()
	_bet_panel.bet_selected.connect(_on_bet_selected)
	right.add_child(_bet_panel)
	var log_panel := UITheme.panel(right)
	var log_content := VBoxContainer.new()
	log_panel.add_child(log_content)
	_event_label = UITheme.label("", 13, UITheme.MUTED)
	_event_label.custom_minimum_size.y = 48
	_event_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	log_content.add_child(_event_label)
	_continue_button = UITheme.button("ПРОДОЛЖИТЬ", UITheme.GREEN)
	_continue_button.visible = false
	_continue_button.pressed.connect(_continue)
	log_content.add_child(_continue_button)

func _update_scout() -> void:
	var scout := find_child("Scout", true, false)
	var text: Label = scout.find_child("Text", true, false)
	var special: Label = scout.find_child("Special", true, false)
	var parts: Array = []
	var groups: Dictionary = {}
	var order: Array = []
	for enemy in _enemies:
		var unit_id: String = enemy.data.id
		if not groups.has(unit_id):
			groups[unit_id] = {"count": 0, "hp": roundi(enemy.data.max_hp), "level": enemy.level, "name": enemy.data.display_name}
			order.append(unit_id)
		groups[unit_id]["count"] += 1
	for unit_id in order:
		var group: Dictionary = groups[unit_id]
		parts.append("%d× %s Ур.%d (%d HP)" % [group["count"], group["name"], group["level"], group["hp"]])
	text.text = "  •  ".join(parts) + "     |     Награда: %d" % BalanceData.wave_reward(RunState.wave)
	special.text = _wave_system.special_description(RunState.wave, RunState.run_number)

func _on_bet_selected(stake: int) -> void:
	if _phase != "bet" or not RunState.choose_bet(stake):
		return
	_phase = "spin"
	_bet_panel.lock()
	_hud.set_status("ПРИЗЫВ АРМИИ", UITheme.BLUE)
	_field.show_message("Крутите барабан или начните бой после любого спина")
	var free_percent := int(float(BalanceData.get_data()["run"]["free_reward_multiplier"]) * 100.0)
	_add_log("Залог %d золота • множитель награды ×%d" % [RunState.stake, RunState.multiplier] if RunState.stake > 0 else "Без ставки • %d%% базовой награды при победе" % free_percent)
	_add_log("Стоимость спинов: %s золота" % " • ".join(BalanceData.get_data()["run"]["spin_costs"].map(func(cost: int) -> String: return str(cost))))
	_refresh_controls()

func _on_spin() -> void:
	if _phase != "spin" or RunState.spins_left <= 0 or not RunState.pay_spin():
		return
	_pending_result = _reel_system.spin(RunState.reel)
	_is_reroll = false
	_reroll_new_lines.clear()
	RunState.spins_left -= 1
	_phase = "spinning"
	_reel_grid.animate_spin(_pending_result, RunState.reel)
	_hud.set_status("БАРАБАН ВРАЩАЕТСЯ", UITheme.GOLD)
	_refresh_controls()

func _on_reroll(column: int) -> void:
	if _phase != "spin" or RunState.reroll_used or _pending_result == null:
		return
	var previous_keys: Array = []
	for line in _pending_result.winning_lines:
		previous_keys.append("%d:%s" % [line["line"], line["symbol"]])
	var previous := _pending_result
	_pending_result = _reel_system.spin_column(previous.grid, column, RunState.reel)
	_reroll_new_lines.clear()
	for line in _pending_result.winning_lines:
		var key := "%d:%s" % [line["line"], line["symbol"]]
		if not previous_keys.has(key):
			_reroll_new_lines.append(line)
	RunState.reroll_used = true
	_is_reroll = true
	_phase = "spinning"
	_reel_grid.animate_column(_pending_result, column, RunState.reel)
	_hud.set_status("ДОКРУТКА КОЛОНКИ %d" % (column + 1), UITheme.GOLD)
	_add_log("Докручивается колонка %d. Остальные ячейки сохранены." % (column + 1))
	_refresh_controls()

func _on_spin_finished() -> void:
	_phase = "spin"
	var lines_to_apply: Array = _reroll_new_lines if _is_reroll else _pending_result.winning_lines
	var effects := _summon_system.resolve(_pending_result, lines_to_apply)
	var summoned := _summon_system.create_allies(effects["units"], _allies)
	_allies.append_array(summoned)
	RunState.damage_bonus += float(effects["damage_bonus"])
	RunState.add_gold(int(effects["gold"]))
	_field.set_units(_allies, _enemies)
	if lines_to_apply.is_empty():
		_add_log("Докрутка не дала новых линий." if _is_reroll else "Спин без линий. Измените ленту после волны, чтобы повысить шансы.")
	else:
		for line in lines_to_apply:
			var symbol := ReelSymbol.new(line["symbol"])
			var effect_text := ""
			match line["effect"]:
				"unit": effect_text = "призван: %s" % symbol.display_name
				"gold": effect_text = "+%d золота" % int(line["amount"])
				"charge": effect_text = "+%d%% урона до конца волны" % int(line["amount"] * 100)
			if line["effect"] in ["gold", "charge"]:
				var fighter_id: String = effects["line_units"][line["line"]]
				effect_text += "; боец: %s" % BalanceData.ally_data(fighter_id)["name"]
			_add_log("Линия %d: %s → %s" % [int(line["line"]) + 1, symbol.display_name, effect_text])
	if RunState.damage_bonus > 0:
		_add_log("Общий заряд армии: +%d%% урона" % int(RunState.damage_bonus * 100))
	_is_reroll = false
	_reroll_new_lines.clear()
	_hud.set_status("ПРИЗЫВ АРМИИ", UITheme.BLUE)
	var cannot_afford := RunState.spins_left > 0 and RunState.gold < RunState.next_spin_cost()
	var wait_for_reroll := not RunState.reroll_used and (RunState.spins_left == 0 or cannot_afford)
	if wait_for_reroll:
		_hud.set_status("ДОКРУТКА ДОСТУПНА", UITheme.GOLD)
		_field.show_message("Спины недоступны. Можно докрутить одну колонку или начать бой досрочно.", UITheme.GOLD)
	elif cannot_afford:
		_hud.set_status("СПИН НЕДОСТУПЕН", UITheme.RED)
		_field.show_message("Недостаточно золота для следующего спина. Бой начинается автоматически.", UITheme.GOLD)
		_add_log("Следующий спин стоит %d золота — доступно %d. Автоматический бой." % [RunState.next_spin_cost(), RunState.gold])
	elif RunState.spins_left > 0:
		_field.show_message("Армия ждёт: осталось спинов — %d. Используйте их или нажмите «В БОЙ ДОСРОЧНО»." % RunState.spins_left, UITheme.GOLD)
	_refresh_controls()
	if (RunState.spins_left == 0 or cannot_afford) and not wait_for_reroll:
		await get_tree().create_timer(float(BalanceData.get_data()["timing"]["result_delay"])).timeout
		if _phase == "spin":
			_start_battle()

func _start_battle() -> void:
	if _phase != "spin":
		return
	_phase = "battle"
	RunState.spins_left = 0
	_battle = BattleSystem.new()
	_battle.setup(_allies, _enemies, RunState.damage_bonus)
	_battle_active = true
	_accumulator = 0.0
	_field.show_message("")
	_hud.set_status("АВТОБОЙ", UITheme.RED)
	_add_log("Бой начался. Досрочный старт завершает фазу спинов.")
	_refresh_controls()

func _process(delta: float) -> void:
	if not _battle_active or _battle == null:
		return
	_accumulator += delta
	var tick := float(BalanceData.get_data()["battle"]["tick_seconds"])
	while _accumulator >= tick and not _battle.finished:
		_battle.step(tick)
		_accumulator -= tick
		for event in _battle.drain_events():
			_field.handle_event(event)
			if event["kind"] != "attack":
				_add_log(event["text"])
	_field.sync_units()
	if _battle.finished:
		_battle_active = false
		_battle_result = _battle.get_result()
		_phase = "resolving"
		_finish_after_delay()

func _finish_after_delay() -> void:
	await get_tree().create_timer(float(BalanceData.get_data()["timing"]["result_delay"])).timeout
	if _phase != "resolving":
		return
	_resolve_battle()

func _resolve_battle() -> void:
	_phase = "result"
	var reward := int(BalanceData.wave_reward(RunState.wave))
	var gold_delta := _bet_system.resolve(RunState.stake, RunState.multiplier, reward, _battle_result.victory)
	RunState.add_gold(gold_delta)
	RunState.record_wave(_battle_result, gold_delta)
	RunState.finished = RunState.should_end_run(_battle_result.victory, _battle_result.surviving_allies) or RunState.wave == 10
	if RunState.wave == 10:
		RunState.won = _battle_result.victory
	RunState.army_roster = _army_save.save_army(_allies, RunState.run_number)
	if RunState.finished:
		RunState.final_army = RunState.army_roster.duplicate(true)
	var result_text := "ПОБЕДА" if _battle_result.victory else "ПОРАЖЕНИЕ"
	var color := UITheme.GREEN if _battle_result.victory else UITheme.RED
	_hud.set_status(result_text, color)
	_field.show_message("%s\n%.1f сек • союзников: %d • врагов: %d" % [result_text, _battle_result.duration, _battle_result.surviving_allies, _battle_result.remaining_enemies], color)
	if _battle_result.victory:
		_add_log("Победа: залог возвращён, выигрыш начислен. Всего +%d золота." % gold_delta)
	else:
		_add_log("%s. Забег окончен; залог сгорел." % _battle_result.reason)
	_continue_button.text = "К ИТОГАМ ЗАБЕГА" if RunState.finished else "В МАГАЗИН  •  НАСТРОИТЬ ЛЕНТУ"
	_continue_button.visible = true
	if RunState.won and RunState.wave == 10 and RunState.run_number < int(BalanceData.get_data()["campaign"]["max_runs"]):
		_continue_button.visible = false
		_add_log("Уровень пройден. Следующий забег начинается автоматически.")
		_auto_next_run()
	_refresh_controls()

func _auto_next_run() -> void:
	await get_tree().create_timer(float(BalanceData.get_data()["timing"]["result_delay"]) * 2.0).timeout
	if _phase == "result" and RunState.won and RunState.run_number < int(BalanceData.get_data()["campaign"]["max_runs"]):
		GameState.start_new_run()

func _continue() -> void:
	if _phase != "result":
		return
	if RunState.finished:
		GameState.show_game_over()
	else:
		GameState.show_shop()

func _refresh_controls() -> void:
	_spins_label.text = "СПИНЫ  %d / %d" % [RunState.spins_left, int(BalanceData.get_data()["run"]["spins_per_wave"])]
	var spin_number := int(BalanceData.get_data()["run"]["spins_per_wave"]) - RunState.spins_left + 1
	var cost := RunState.next_spin_cost()
	_spin_button.text = "СПИН %d  •  %s" % [spin_number, "БЕСПЛАТНО" if cost == 0 else "%d ЗОЛОТА" % cost]
	if RunState.spins_left <= 0:
		_spin_button.text = "СПИНЫ ЗАКОНЧИЛИСЬ"
	_spin_button.disabled = _phase != "spin" or RunState.spins_left <= 0 or RunState.gold < cost
	_spin_button.tooltip_text = "Нужно %d золота; можно начать бой досрочно" % cost if RunState.gold < cost else ""
	_fight_button.disabled = _phase != "spin" or (RunState.spins_left == int(BalanceData.get_data()["run"]["spins_per_wave"]) and _allies.is_empty())
	for reroll in _reroll_buttons:
		reroll.disabled = _phase != "spin" or RunState.reroll_used or RunState.spins_left == int(BalanceData.get_data()["run"]["spins_per_wave"])
		reroll.tooltip_text = "Докрутка уже использована в этой волне" if RunState.reroll_used else "Перекрутить три ячейки этой колонки"
	_bet_panel.visible = _phase == "bet"

func _add_log(text: String) -> void:
	_events.append(text)
	while _events.size() > 3:
		_events.pop_front()
	if _event_label != null:
		_event_label.text = "\n".join(_events)

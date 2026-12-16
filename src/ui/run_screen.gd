extends Control

const RibbonGridScene := preload("res://scenes/components/ribbon_grid.tscn")
const HudScene := preload("res://scenes/components/hud.tscn")
const ChallengePanelScene := preload("res://scenes/components/challenge_panel.tscn")
const BattleFieldScene := preload("res://scenes/components/battle_field.tscn")

var _ribbon_system := RibbonSystem.new()
var _summon_system := SummonSystem.new()
var _wave_system := WaveSystem.new()
var _challenge_system := ChallengeSystem.new()
var _army_save := ArmySaveSystem.new()
var _loot_system := LootSystem.new()
var _magic := MagicSystem.new(false)
var _hud: PanelContainer
var _challenge_panel: PanelContainer
var _ribbon_grid: Control
var _field: Control
var _audio: BattleAudio
var _spell_hand: SpellHand
var _muster_button: Button
var _fight_button: Button
var _wave_edit_button: Button
var _wave_editor: WaveEditor
var _refresh_buttons: Array = []
var _continue_button: Button
var _retry_button: Button
var _backpack_button: Button
var _menu_button: Button
var _exit_confirm: ConfirmationDialog
var _phase_before_exit: String = ""
var _battle_active_before_exit: bool = false
var _musters_label: Label
var _event_label: Label
var _allies: Array = []
var _enemies: Array = []
var _pending_result: MusterResult
var _is_redraw: bool = false
var _redraw_new_lines: Array = []
var _battle: BattleSystem
var _battle_result: BattleResult
var _battle_active: bool = false
var _awaiting_spell_target: bool = false
var _accumulator: float = 0.0
var _phase: String = "challenge"
var _events: Array = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	RunState.normalize_army()
	RunState.store_wave_snapshot()
	_allies = _summon_system.create_allies(RunState.army_roster)
	_enemies = _wave_system.create_enemies(RunState.wave, 1)
	_field.set_units(_allies, _enemies)
	_field.show_message("Сделайте вызов, затем соберите армию за %d призыва" % RunState.max_musters_per_wave())
	_update_scout()
	_refresh_controls()
	_add_log("Разведка завершена. Выберите риск — состав врагов уже известен.")
	if not _allies.is_empty():
		var source := "Перешли с прошлой волны" if not RunState.history.is_empty() else "Стартовый отряд"
		_add_log("%s: %d бойцов." % [source, _allies.size()])

func _build_ui() -> void:
	_audio = BattleAudio.new()
	add_child(_audio)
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
	var title := UITheme.label("КОНСТРУКТОР ЛЕНТЫ", 16, UITheme.GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot_header.add_child(title)
	_musters_label = UITheme.label("", 13, UITheme.MUTED)
	slot_header.add_child(_musters_label)
	_ribbon_grid = RibbonGridScene.instantiate()
	_ribbon_grid.muster_finished.connect(_on_muster_finished)
	slot_content.add_child(_ribbon_grid)
	var redraw_hint := UITheme.label("ПЕРЕБРОС КОЛОНКИ  •  1 РАЗ ЗА ВОЛНУ", 11, UITheme.MUTED)
	redraw_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slot_content.add_child(redraw_hint)
	var redraw_row := HBoxContainer.new()
	redraw_row.add_theme_constant_override("separation", 7)
	slot_content.add_child(redraw_row)
	for column in range(3):
		var redraw := UITheme.button("↻  %d" % (column + 1), UITheme.BLUE)
		redraw.custom_minimum_size.y = 38
		redraw.add_theme_font_size_override("font_size", 14)
		redraw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		redraw.pressed.connect(_on_redraw.bind(column))
		redraw_row.add_child(redraw)
		_refresh_buttons.append(redraw)
	var lines_hint := UITheme.label("8 линий: 3 горизонтали + 3 вертикали + 2 диагонали\nОдинаковый символ на линии активирует эффект", 12, UITheme.MUTED)
	lines_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slot_content.add_child(lines_hint)
	_muster_button = UITheme.button("ПРИЗВАТЬ ВОЙСКО", UITheme.GOLD)
	_muster_button.pressed.connect(_on_muster)
	slot_content.add_child(_muster_button)
	_fight_button = UITheme.button("В БОЙ ДОСРОЧНО  •  остаток призывов пропадает", UITheme.BLUE)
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
	var scout_header := HBoxContainer.new()
	scout_header.add_theme_constant_override("separation", 8)
	scout_content.add_child(scout_header)
	var scout_title := UITheme.label("РАЗВЕДКА  •  ПРОТИВНИК ИЗВЕСТЕН ДО ВЫЗОВЫ", 13, UITheme.RED)
	scout_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scout_header.add_child(scout_title)
	_menu_button = UITheme.button("ВЫХОД В МЕНЮ", UITheme.RED)
	_menu_button.custom_minimum_size = Vector2(160, 34)
	_menu_button.add_theme_font_size_override("font_size", 13)
	_menu_button.pressed.connect(_ask_exit_to_menu)
	scout_header.add_child(_menu_button)
	_wave_edit_button = UITheme.button("ИЗМЕНИТЬ СОСТАВ ВОЛНЫ", UITheme.GOLD)
	_wave_edit_button.custom_minimum_size.y = 36
	_wave_edit_button.add_theme_font_size_override("font_size", 13)
	_wave_edit_button.pressed.connect(_open_wave_editor)
	scout_content.add_child(_wave_edit_button)
	var scout_text := UITheme.label("", 15)
	scout_text.name = "Text"
	scout_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	scout_content.add_child(scout_text)
	var scout_special := UITheme.label("", 12, UITheme.MUTED)
	scout_special.name = "Special"
	scout_special.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	scout_content.add_child(scout_special)
	_field = BattleFieldScene.instantiate()
	_field.spell_dropped.connect(_on_spell_dropped)
	right.add_child(_field)
	_spell_hand = SpellHand.new()
	_spell_hand.spell_requested.connect(_on_spell_requested)
	_spell_hand.spell_targeting_started.connect(_on_spell_targeting_started)
	_spell_hand.spell_targeting_finished.connect(_on_spell_targeting_finished)
	right.add_child(_spell_hand)
	_challenge_panel = ChallengePanelScene.instantiate()
	_challenge_panel.challenge_selected.connect(_on_challenge_selected)
	right.add_child(_challenge_panel)
	var log_panel := UITheme.panel(right)
	var log_content := VBoxContainer.new()
	log_panel.add_child(log_content)
	_event_label = UITheme.label("", 13, UITheme.MUTED)
	_event_label.custom_minimum_size.y = 48
	_event_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	log_content.add_child(_event_label)
	_backpack_button = UITheme.button("РЮКЗАК", UITheme.BLUE)
	_backpack_button.pressed.connect(_open_backpack)
	log_content.add_child(_backpack_button)
	_continue_button = UITheme.button("ПРОДОЛЖИТЬ", UITheme.GREEN)
	_continue_button.visible = false
	_continue_button.pressed.connect(_continue)
	log_content.add_child(_continue_button)
	_retry_button = UITheme.button("ВТОРОЙ ШАНС  •  ПЕРЕИГРАТЬ ВОЛНУ", UITheme.GOLD)
	_retry_button.add_theme_font_size_override("font_size", 13)
	_retry_button.visible = false
	_retry_button.pressed.connect(_retry_wave)
	log_content.add_child(_retry_button)
	_exit_confirm = ConfirmationDialog.new()
	_exit_confirm.title = "Покинуть кампанию"
	_exit_confirm.dialog_text = "Вернуться в казну?\nТекущий поход будет потерян, а золото не попадёт в казну."
	_exit_confirm.ok_button_text = "Покинуть поход"
	_exit_confirm.cancel_button_text = "Остаться"
	_exit_confirm.confirmed.connect(_exit_to_menu)
	_exit_confirm.canceled.connect(_cancel_exit_to_menu)
	add_child(_exit_confirm)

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
	var boss_mark := "  •  БОСС" if BalanceData.is_boss_wave(RunState.wave) else ""
	text.text = "ВОЛНА %d / %d%s     |     Награда: %d" % [RunState.wave, BalanceData.campaign_waves(), boss_mark, BalanceData.wave_reward(RunState.wave)]
	text.text += "\n" + "  •  ".join(parts)
	special.text = _wave_system.special_description(RunState.wave, 1)

func _can_edit_wave() -> bool:
	return _phase in ["challenge", "muster"] and _pending_result == null and RunState.musters_left == RunState.max_musters_per_wave()

func _open_wave_editor() -> void:
	if not _can_edit_wave() or _wave_editor != null:
		return
	_wave_editor = WaveEditor.new()
	_wave_editor.wave = RunState.wave
	_wave_editor.run_number = 1
	_wave_editor.composition_changed.connect(_refresh_wave_enemies)
	_wave_editor.tree_exiting.connect(func() -> void: _wave_editor = null)
	add_child(_wave_editor)
	_wave_editor.popup_centered(Vector2i(760, 720))

func _refresh_wave_enemies() -> void:
	_enemies = _wave_system.create_enemies(RunState.wave, 1, RunState.enemy_power())
	_field.set_units(_allies, _enemies)
	_update_scout()

func _on_challenge_selected(fee: int) -> void:
	if _phase != "challenge" or not RunState.choose_challenge(fee):
		return
	_phase = "muster"
	_challenge_panel.lock()
	_refresh_wave_enemies()
	_hud.set_status("ПРИЗЫВ АРМИИ", UITheme.BLUE)
	_field.show_message("Призовите войско или начните бой после любого призыва")
	var free_percent := int(float(BalanceData.get_data()["run"]["free_reward_multiplier"]) * 100.0)
	_add_log("Взнос %d золота • множитель награды ×%d" % [RunState.fee, RunState.multiplier] if RunState.fee > 0 else "Без вызова • %d%% базовой награды при победе" % free_percent)
	_add_log("Стоимость призывов: %s золота" % " • ".join(BalanceData.get_data()["run"]["muster_costs"].map(func(cost: int) -> String: return str(cost))))
	_refresh_controls()

func _on_muster() -> void:
	if _phase != "muster" or RunState.musters_left <= 0 or not RunState.pay_muster():
		return
	_pending_result = _ribbon_system.muster(RunState.ribbon)
	_is_redraw = false
	_redraw_new_lines.clear()
	RunState.musters_left -= 1
	_phase = "mustering"
	_ribbon_grid.animate_muster(_pending_result, RunState.ribbon)
	_hud.set_status("ЛЕНТА ДВИЖЕТСЯ", UITheme.GOLD)
	_refresh_controls()

func _on_redraw(column: int) -> void:
	if _phase != "muster" or not RunState.can_redraw() or _pending_result == null:
		return
	if not RunState.consume_redraw():
		return
	var previous_keys: Array = []
	for line in _pending_result.winning_lines:
		previous_keys.append("%d:%s" % [line["line"], line["symbol"]])
	var previous := _pending_result
	_pending_result = _ribbon_system.muster_column(previous.grid, column, RunState.ribbon)
	_redraw_new_lines.clear()
	for line in _pending_result.winning_lines:
		var key := "%d:%s" % [line["line"], line["symbol"]]
		if not previous_keys.has(key):
			_redraw_new_lines.append(line)
	_is_redraw = true
	_phase = "mustering"
	_ribbon_grid.animate_column(_pending_result, column, RunState.ribbon)
	_hud.set_status("ПЕРЕБРОС КОЛОНКИ %d" % (column + 1), UITheme.GOLD)
	_add_log("Перебрасывается колонка %d. Остальные ячейки сохранены." % (column + 1))
	_refresh_controls()

func _on_muster_finished() -> void:
	_phase = "muster"
	var lines_to_apply: Array = _redraw_new_lines if _is_redraw else _pending_result.winning_lines
	var effects := _summon_system.resolve(_pending_result, lines_to_apply)
	var summoned := _summon_system.create_allies(effects["units"], _allies)
	_allies.append_array(summoned)
	RunState.damage_bonus += float(effects["damage_bonus"])
	RunState.add_gold(int(effects["gold"]))
	_field.set_units(_allies, _enemies)
	if lines_to_apply.is_empty():
		_add_log("Переброс не дал новых линий." if _is_redraw else "Призыв без линий. Измените ленту после волны, чтобы повысить шансы.")
	else:
		for line in lines_to_apply:
			var symbol := RibbonSymbol.new(line["symbol"])
			var effect_text := ""
			match line["effect"]:
				"unit":
					var unit_count := int(effects["line_counts"].get(line["line"], 1))
					effect_text = ("призваны: %d× %s" % [unit_count, symbol.display_name]) if unit_count > 1 else ("призван: %s" % symbol.display_name)
				"gold": effect_text = "+%d золота" % int(line["amount"])
				"charge": effect_text = "+%d%% урона до конца волны" % int(line["amount"] * 100)
			if line["effect"] in ["gold", "charge"]:
				var fighter_id: String = effects["line_units"][line["line"]]
				effect_text += "; боец: %s" % BalanceData.ally_data(fighter_id)["name"]
			_add_log("Линия %d: %s → %s" % [int(line["line"]) + 1, symbol.display_name, effect_text])
	if RunState.damage_bonus > 0:
		_add_log("Общий заряд армии: +%d%% урона" % int(RunState.damage_bonus * 100))
	_is_redraw = false
	_redraw_new_lines.clear()
	_hud.set_status("ПРИЗЫВ АРМИИ", UITheme.BLUE)
	var cannot_afford := RunState.musters_left > 0 and RunState.gold < RunState.next_muster_cost()
	var wait_for_redraw := RunState.can_redraw() and (RunState.musters_left == 0 or cannot_afford)
	if wait_for_redraw:
		_hud.set_status("ПЕРЕБРОС ДОСТУПЕН", UITheme.GOLD)
		_field.show_message("Призывы недоступны. Можно перебросить одну колонку или начать бой досрочно.", UITheme.GOLD)
	elif cannot_afford:
		_hud.set_status("ПРИЗЫВ НЕДОСТУПЕН", UITheme.RED)
		_field.show_message("Недостаточно золота для следующего призыва. Бой начинается автоматически.", UITheme.GOLD)
		_add_log("Следующий призыв стоит %d золота — доступно %d. Автоматический бой." % [RunState.next_muster_cost(), RunState.gold])
	elif RunState.musters_left > 0:
		_field.show_message("Армия ждёт: осталось призывов — %d. Используйте их или нажмите «В БОЙ ДОСРОЧНО»." % RunState.musters_left, UITheme.GOLD)
	_refresh_controls()
	if (RunState.musters_left == 0 or cannot_afford) and not wait_for_redraw:
		await get_tree().create_timer(float(BalanceData.get_data()["timing"]["result_delay"])).timeout
		if _phase == "muster":
			_start_battle()

func _start_battle() -> void:
	if _phase != "muster":
		return
	_phase = "battle"
	RunState.musters_left = 0
	RunState.battle_loot_bonuses = _loot_system.army_bonuses_from_units(_allies)
	for entry in RunState.spell_hand:
		var data := MagicSystem.spell_data(str(entry["id"]))
		if data.get("effect", "") == "loot":
			RunState.battle_loot_bonuses["quantity"] = float(RunState.battle_loot_bonuses["quantity"]) + float(data["quantity"])
	_battle = BattleSystem.new()
	_battle.setup(_allies, _enemies, RunState.damage_bonus, RunState.enemy_power())
	_magic.apply_passives(_battle)
	_audio.start_battle(_battle)
	_field.set_battle(_battle)
	_battle_active = true
	_awaiting_spell_target = false
	_accumulator = 0.0
	_field.show_message("")
	_hud.set_status("АВТОБОЙ", UITheme.RED)
	_add_log("Бой начался. Досрочный старт завершает фазу призывов.")
	_refresh_controls()

func _process(delta: float) -> void:
	if not _battle_active or _battle == null:
		return
	_accumulator += delta * _battle_time_scale()
	var tick := float(BalanceData.get_data()["battle"]["tick_seconds"])
	while _accumulator >= tick and not _battle.finished:
		_battle.step(tick)
		_accumulator -= tick
		for event in _battle.drain_events():
			_field.handle_event(event)
			_audio.handle_event(event)
			if event["kind"] != "attack":
				_add_log(event["text"])
	_field.set_rifts(_battle.rifts)
	_field.sync_units()
	if _battle.finished:
		_battle_active = false
		_audio.finish_battle(_battle.victory)
		_battle_result = _battle.get_result()
		_phase = "resolving"
		_awaiting_spell_target = false
		_refresh_controls()
		_finish_after_delay()

func _battle_time_scale() -> float:
	var battle: Dictionary = BalanceData.get_data()["battle"]
	return float(battle["spell_targeting_time_scale"]) if _awaiting_spell_target else float(battle["time_scale"])

func _finish_after_delay() -> void:
	await get_tree().create_timer(float(BalanceData.get_data()["timing"]["result_delay"])).timeout
	if _phase != "resolving":
		return
	_resolve_battle()

func _resolve_battle() -> void:
	_phase = "result"
	var reward := int(BalanceData.wave_reward(RunState.wave))
	var gold_delta := _challenge_system.resolve(RunState.fee, RunState.multiplier, reward, _battle_result.victory)
	RunState.add_gold(gold_delta)
	_loot_system.resolve_after_battle(_allies, _battle.enemies)
	_magic.finish_wave()
	RunState.record_wave(_battle_result, gold_delta)
	var final_wave := BalanceData.is_final_wave(RunState.wave)
	RunState.finished = not _battle_result.victory or final_wave
	RunState.won = final_wave and _battle_result.victory
	RunState.army_roster = _army_save.save_army(_allies, RunState.run_number, RunState.backpack, RunState.next_item_uid, RunState.legendary_pity)
	if RunState.finished:
		RunState.final_army = RunState.army_roster.duplicate(true)
	var result_text := "ПОБЕДА" if _battle_result.victory else "ПОРАЖЕНИЕ"
	var color := UITheme.GREEN if _battle_result.victory else UITheme.RED
	_hud.set_status(result_text, color)
	_field.show_message("%s\n%.1f сек • союзников: %d • врагов: %d" % [result_text, _battle_result.duration, _battle_result.surviving_allies, _battle_result.remaining_enemies], color)
	if _battle_result.victory:
		_add_log("Победа: взнос возвращён, награда начислена. Всего +%d золота." % gold_delta)
	else:
		_add_log("%s. Забег окончен; взнос потерян." % _battle_result.reason)
	_add_log("Добыча: %d • сохранено вещей погибших: %d • потеряно: %d" % [RunState.pending_loot.size(), RunState.loot_report["recovered"].size(), RunState.loot_report["lost"].size()])
	_continue_button.text = "РАСПРЕДЕЛИТЬ ЛУТ  •  %d" % RunState.pending_loot.size()
	_continue_button.visible = true
	_retry_button.visible = not _battle_result.victory and RunState.can_retry_wave()
	_refresh_controls()

func _on_spell_targeting_started(index: int) -> void:
	if _phase != "battle" or index < 0 or index >= RunState.spell_hand.size():
		return
	_awaiting_spell_target = true
	var data := MagicSystem.spell_data(str(RunState.spell_hand[index]["id"]))
	_hud.set_status("ВЫБЕРИТЕ ОБЛАСТЬ  •  %.2f×" % _battle_time_scale(), UITheme.GOLD)
	_add_log("Перетащите «%s» на нужную область поля. Бой замедлен." % data["name"])

func _on_spell_targeting_finished(_index: int) -> void:
	if not _awaiting_spell_target:
		return
	_awaiting_spell_target = false
	if _phase == "battle":
		_hud.set_status("АВТОБОЙ", UITheme.RED)

func _on_spell_requested(index: int) -> void:
	if _phase != "battle" or index < 0 or index >= RunState.spell_hand.size():
		return
	var data := MagicSystem.spell_data(str(RunState.spell_hand[index]["id"]))
	if data.get("type", "") == "target":
		_awaiting_spell_target = false
		_add_log("Перетащите «%s» на поле. Бой замедлится только во время перетаскивания." % data["name"])
		return
	_awaiting_spell_target = false
	_cast_spell(index)

func _on_spell_dropped(index: int, logical_position: Vector2) -> void:
	if _phase == "battle":
		_awaiting_spell_target = false
		_cast_spell(index, logical_position)

func _cast_spell(index: int, target: Vector2 = Vector2.INF) -> void:
	var result := _magic.use_spell(index, _battle, target)
	_add_log(result["message"])
	if result["success"]:
		_hud.set_status("ЗАКЛИНАНИЕ ПРИМЕНЕНО", UITheme.GOLD)
	else:
		_hud.set_status("КАРТА СОХРАНЕНА", UITheme.RED)
	_refresh_controls()

func _continue() -> void:
	if _phase == "result":
		GameState.show_loot()

func _retry_wave() -> void:
	if not RunState.retry_wave():
		return
	_retry_button.visible = false
	GameState.show_run()

func _open_backpack() -> void:
	if _phase == "challenge":
		GameState.show_loot(true)

func _ask_exit_to_menu() -> void:
	if _phase in ["mustering", "resolving", "exit_prompt"]:
		return
	_phase_before_exit = _phase
	_battle_active_before_exit = _battle_active
	_phase = "exit_prompt"
	_battle_active = false
	_refresh_controls()
	_exit_confirm.popup_centered(Vector2i(540, 190))

func _cancel_exit_to_menu() -> void:
	if _phase != "exit_prompt":
		return
	_phase = _phase_before_exit
	_battle_active = _battle_active_before_exit
	_refresh_controls()

func _exit_to_menu() -> void:
	if _phase != "exit_prompt":
		return
	_battle_active = false
	GameState.show_meta()

func _refresh_controls() -> void:
	_musters_label.text = "ПРИЗЫВЫ  %d / %d" % [RunState.musters_left, RunState.max_musters_per_wave()]
	var muster_number := RunState.max_musters_per_wave() - RunState.musters_left + 1
	var cost := RunState.next_muster_cost()
	_muster_button.text = "ПРИЗЫВ %d  •  %s" % [muster_number, "БЕСПЛАТНО" if cost == 0 else "%d ЗОЛОТА" % cost]
	if RunState.musters_left <= 0:
		_muster_button.text = "ПРИЗЫВЫ ЗАКОНЧИЛИСЬ"
	_muster_button.disabled = _phase != "muster" or RunState.musters_left <= 0 or RunState.gold < cost
	_muster_button.tooltip_text = "Нужно %d золота; можно начать бой досрочно" % cost if RunState.gold < cost else ""
	_fight_button.disabled = _phase != "muster" or (RunState.musters_left == RunState.max_musters_per_wave() and _allies.is_empty())
	for redraw in _refresh_buttons:
		redraw.disabled = _phase != "muster" or not RunState.can_redraw() or RunState.musters_left == RunState.max_musters_per_wave()
		redraw.tooltip_text = "Перебросы на эту волну закончились" if not RunState.can_redraw() else "Заменить три ячейки этой колонки (осталось %d)" % RunState.redraws_left
	_challenge_panel.visible = _phase == "challenge"
	_wave_edit_button.visible = _can_edit_wave()
	_spell_hand.set_battle_active(_phase == "battle" and _battle_active)
	_field.accept_spell_drops = _phase == "battle" and _battle_active
	_backpack_button.visible = _phase == "challenge"
	_backpack_button.text = "РЮКЗАК  •  %d" % RunState.backpack.size()
	_menu_button.disabled = _phase in ["mustering", "resolving", "exit_prompt"]

func _add_log(text: String) -> void:
	_events.append(text)
	while _events.size() > 3:
		_events.pop_front()
	if _event_label != null:
		_event_label.text = "\n".join(_events)

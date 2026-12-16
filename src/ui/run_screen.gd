extends Control

const HudScene := preload("res://scenes/components/hud.tscn")
const BattleFieldScene := preload("res://scenes/components/battle_field.tscn")

var _summon_system := SummonSystem.new()
var _wave_system := WaveSystem.new()
var _army_save := ArmySaveSystem.new()
var _loot_system := LootSystem.new()
var _magic := MagicSystem.new(false)
var _hud: PanelContainer
var _field: Control
var _audio: BattleAudio
var _spell_hand: SpellHand
var _reserve: Array = []
var _choices: Dictionary = {}
var _fight_button: Button
var _wave_edit_button: Button
var _wave_editor: WaveEditor
var _continue_button: Button
var _retry_button: Button
var _backpack_button: Button
var _menu_button: Button
var _exit_confirm: ConfirmationDialog
var _phase_before_exit: String = ""
var _battle_active_before_exit: bool = false
var _musters_label: Label
var _slot_summary: Label
var _cost_summary: Label
var _allies: Array = []
var _enemies: Array = []
var _battle: BattleSystem
var _battle_result: BattleResult
var _battle_active: bool = false
var _awaiting_spell_target: bool = false
var _accumulator: float = 0.0
var _difficulty_buttons: Array[Button] = []
var _difficulty_info: Label
var _phase: String = "difficulty"
var _events: Array = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_phase = "difficulty" if RunState.difficulty < 0 else "muster"
	_build_ui()
	RunState.normalize_army()
	RunState.store_wave_snapshot()
	_allies = _summon_system.create_allies(RunState.army_roster)
	_enemies = _wave_system.create_enemies(RunState.wave, 1, RunState.enemy_power())
	_field.set_units(_allies, _enemies)
	_field.show_message("Выберите сложность волны" if _phase == "difficulty" else "Выберите подкрепление или начните бой")
	_refresh_controls()
	_add_log("Разведка завершена. Подкрепления доступны до начала боя.")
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
	slot_content.add_child(UITheme.heading("СЛОЖНОСТЬ  •  НАГРАДА ЗА ПОБЕДУ", 16, UITheme.GOLD))
	var levels := HBoxContainer.new()
	levels.add_theme_constant_override("separation", 5)
	slot_content.add_child(levels)
	for i in range(RunState.DIFFICULTIES.size()):
		var button := UITheme.button("", UITheme.GOLD)
		button.add_theme_font_size_override("font_size", 14)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 78
		button.pressed.connect(_select_difficulty.bind(i))
		levels.add_child(button)
		_difficulty_buttons.append(button)
	_difficulty_info = UITheme.label("", 14, UITheme.MUTED)
	_difficulty_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slot_content.add_child(_difficulty_info)
	var slot_header := HBoxContainer.new()
	slot_content.add_child(slot_header)
	var title := UITheme.heading("ПОДКРЕПЛЕНИЯ", 18, UITheme.GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot_header.add_child(title)
	_musters_label = UITheme.label("", 13, UITheme.MUTED)
	slot_header.add_child(_musters_label)
	_reserve = RunState.ribbon.duplicate()
	for id in _reserve:
		if _choices.has(id):
			continue
		var effect := _summon_system.reinforcement(id)
		if effect.is_empty():
			continue
		var caption := "%s ×2" % BalanceData.ally_data(effect["units"][0])["name"]
		if effect["units"].size() == 1:
			caption = str(BalanceData.ally_data(effect["units"][0])["name"])
			caption += " + %d золота" % effect["gold"] if effect["gold"] > 0 else " + %d%% урона" % roundi(effect["damage_bonus"] * 100)
		var choice := UITheme.button(caption, UITheme.BLUE)
		choice.custom_minimum_size.y = 52
		choice.pressed.connect(_recruit.bind(id))
		_choices[id] = [choice, caption]
		slot_content.add_child(choice)
	var hint := UITheme.label("После последнего призыва начнётся бой. Запас\nкарт восстанавливается после волны.", 14, UITheme.MUTED)
	slot_content.add_child(hint)
	_fight_button = UITheme.primary_button("НАЧАТЬ БОЙ")
	_fight_button.add_theme_font_size_override("font_size", 13)
	_fight_button.pressed.connect(_start_battle)
	slot_content.add_child(_fight_button)
	var flexible_space := Control.new()
	flexible_space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slot_content.add_child(flexible_space)
	var summary_panel := PanelContainer.new()
	summary_panel.add_theme_stylebox_override("panel", UITheme.style(UITheme.INSET, UITheme.BORDER.darkened(0.2)))
	slot_content.add_child(summary_panel)
	var summary_box := VBoxContainer.new()
	summary_box.add_theme_constant_override("separation", 4)
	summary_panel.add_child(summary_box)
	_slot_summary = UITheme.label("", 12, UITheme.BLUE)
	summary_box.add_child(_slot_summary)
	_cost_summary = UITheme.label("", 13, UITheme.GOLD)
	summary_box.add_child(_cost_summary)
	var utility_row := HBoxContainer.new()
	utility_row.add_theme_constant_override("separation", 6)
	summary_box.add_child(utility_row)
	_backpack_button = UITheme.button("РЮКЗАК", UITheme.BLUE)
	_backpack_button.custom_minimum_size.y = 34
	_backpack_button.add_theme_font_size_override("font_size", 11)
	_backpack_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_backpack_button.pressed.connect(_open_backpack)
	utility_row.add_child(_backpack_button)
	_wave_edit_button = UITheme.button("ОТЛАДКА", UITheme.MUTED)
	_wave_edit_button.custom_minimum_size.y = 34
	_wave_edit_button.add_theme_font_size_override("font_size", 11)
	_wave_edit_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wave_edit_button.tooltip_text = "Изменить состав волны для отладки"
	_wave_edit_button.pressed.connect(_open_wave_editor)
	utility_row.add_child(_wave_edit_button)
	_menu_button = UITheme.button("ВЫХОД", UITheme.RED)
	_menu_button.custom_minimum_size.y = 34
	_menu_button.add_theme_font_size_override("font_size", 11)
	_menu_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu_button.pressed.connect(_ask_exit_to_menu)
	utility_row.add_child(_menu_button)
	_continue_button = UITheme.primary_button("ПРОДОЛЖИТЬ")
	_continue_button.visible = false
	_continue_button.pressed.connect(_continue)
	slot_content.add_child(_continue_button)
	_retry_button = UITheme.button("ВТОРОЙ ШАНС  •  ПЕРЕИГРАТЬ ВОЛНУ", UITheme.GOLD)
	_retry_button.add_theme_font_size_override("font_size", 12)
	_retry_button.visible = false
	_retry_button.pressed.connect(_retry_wave)
	slot_content.add_child(_retry_button)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	main.add_child(right)
	_field = BattleFieldScene.instantiate()
	_field.spell_dropped.connect(_on_spell_dropped)
	right.add_child(_field)
	_spell_hand = SpellHand.new()
	_spell_hand.spell_requested.connect(_on_spell_requested)
	_spell_hand.spell_targeting_started.connect(_on_spell_targeting_started)
	_spell_hand.spell_targeting_finished.connect(_on_spell_targeting_finished)
	right.add_child(_spell_hand)
	_exit_confirm = ConfirmationDialog.new()
	_exit_confirm.title = "Покинуть кампанию"
	_exit_confirm.dialog_text = "Вернуться в казну?\nТекущий поход будет потерян, а золото не попадёт в казну."
	_exit_confirm.ok_button_text = "Покинуть поход"
	_exit_confirm.cancel_button_text = "Остаться"
	_exit_confirm.confirmed.connect(_exit_to_menu)
	_exit_confirm.canceled.connect(_cancel_exit_to_menu)
	add_child(_exit_confirm)

func _can_edit_wave() -> bool:
	return _phase in ["difficulty","muster"] and RunState.musters_left == RunState.max_musters_per_wave()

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

func _select_difficulty(level: int) -> void:
	if _phase != "difficulty" or not RunState.choose_difficulty(level):
		return
	_phase = "muster"
	_refresh_wave_enemies()
	_field.show_message("Выберите подкрепление или начните бой")
	_refresh_controls()

func _refresh_wave_enemies() -> void:
	_enemies = _wave_system.create_enemies(RunState.wave, 1, RunState.enemy_power())
	_field.set_units(_allies, _enemies)

func _recruit(id: String) -> void:
	if _phase != "muster":
		return
	var effects := _summon_system.recruit(id, _reserve)
	if effects.is_empty():
		return
	var summoned := _summon_system.create_allies(effects["units"], _allies)
	_allies.append_array(summoned)
	_field.set_units(_allies, _enemies)
	_add_log("Подкрепление: %s" % _choices[id][1])
	_refresh_controls()
	if RunState.musters_left == 0:
		_start_battle()
	else:
		_field.show_message("Выберите подкрепление или начните бой")

func _start_battle() -> void:
	if _phase != "muster" or RunState.difficulty < 0:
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
	var gold_delta: int = RunState.victory_gold(_battle_result.victory)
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
		_add_log("Победа! Награда за волну: +%d золота." % gold_delta)
	else:
		_add_log("%s. Поход завершён." % _battle_result.reason)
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
	if _can_edit_wave():
		GameState.show_loot(true)

func _ask_exit_to_menu() -> void:
	if _phase in ["resolving", "exit_prompt"]:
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
	var phase_index: int = {"difficulty": 0, "muster": 1, "battle": 2, "resolving": 2, "result": 3}.get(_phase, 0)
	_hud.set_phase(phase_index)
	_hud.refresh()
	for i in range(_difficulty_buttons.size()):
		var button := _difficulty_buttons[i]
		var level: Dictionary = RunState.DIFFICULTIES[i]
		var chosen := i == RunState.difficulty
		button.text = "%s\nВраги %d%%\n+%d золота" % [level.name, roundi(level.power * 100), RunState.wave_reward(RunState.wave, i)]
		button.tooltip_text = "Здоровье и урон врагов: %d%%. Выбор бесплатный." % roundi(level.power * 100)
		button.disabled = _phase != "difficulty"
		UITheme.select_button(button, chosen, UITheme.GOLD)
		button.add_theme_color_override("font_color", UITheme.GOLD if chosen else UITheme.TEXT)
		button.add_theme_color_override("font_disabled_color", UITheme.GOLD if chosen else UITheme.MUTED)
	if RunState.difficulty < 0:
		_difficulty_info.text = "Выберите один вариант до конца волны"
	else:
		_difficulty_info.text = "Здоровье и урон врагов: %d%%" % roundi(RunState.enemy_power() * 100.0)
	_musters_label.text = "ПРИЗЫВЫ  %d / %d" % [RunState.musters_left, RunState.max_musters_per_wave()]
	_slot_summary.text = "АРМИЯ  %d   •   ЛЕНТА  %d / %d" % [_allies.size(), RunState.ribbon.size(), int(BalanceData.get_data()["run"]["max_ribbon_size"])]
	var cost := RunState.next_muster_cost()
	_cost_summary.text = "Призыв бесплатно" if cost == 0 else "Стоимость призыва: %d золота" % cost
	if RunState.musters_left <= 0:
		_cost_summary.text = "Призыв завершён"
	for id in _choices:
		var btn: Button = _choices[id][0]
		btn.text = "%s   •   запас %d" % [_choices[id][1], _reserve.count(id)]
		btn.disabled = _phase != "muster" or RunState.musters_left <= 0 or RunState.gold < cost or not _reserve.has(id)
	_fight_button.disabled = _phase != "muster"

	_wave_edit_button.visible = _can_edit_wave()
	_spell_hand.set_battle_active(_phase == "battle" and _battle_active)
	_field.accept_spell_drops = _phase == "battle" and _battle_active
	_backpack_button.visible = _can_edit_wave()
	_backpack_button.text = "РЮКЗАК  •  %d" % RunState.backpack.size()
	_menu_button.disabled = _phase in ["resolving", "exit_prompt"]

func _add_log(text: String) -> void:
	_events.append(text)
	while _events.size() > 3:
		_events.pop_front()

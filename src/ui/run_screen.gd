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
const Kit = preload("strongholds/kit.gd")
const UI = preload("strongholds/campaign.gd")
var _page: VBoxContainer
var _levels: VBoxContainer
var _report: VBoxContainer
var _orders: VBoxContainer
var _roster: Label
var _hint: Label
var _panorama: Control
var _combat: VBoxContainer
var _chronicle: Label
var _allies_tag: Label
var _enemy_tag: Label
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
	_refresh_controls()
	_add_log("Разведка завершена. Подкрепления доступны до начала боя.")
	if not _allies.is_empty():
		var source := "Перешли с прошлой волны" if not RunState.history.is_empty() else "Стартовый отряд"
		_add_log("%s: %d бойцов." % [source, _allies.size()])

func _build_ui() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_audio = BattleAudio.new()
	add_child(_audio)
	var background := Kit.panel("oak")
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page = VBoxContainer.new()
	_page.add_theme_constant_override("separation",10)
	add_child(_page)
	_hud = HudScene.instantiate()
	_page.add_child(_hud)
	var main := UI.row(_page,10)
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var panel := UI.panel(main)
	panel.custom_minimum_size.x = 344
	var left := UI.stack(panel,10)
	_levels = UI.stack(left,12)
	_levels.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UI.text(_levels,"Сложность волны",24,Kit.TEXT,true)
	UI.text(_levels,"Выберите один вариант до начала боя.",15,Kit.MUTED)
	_levels.add_child(Kit.separator())
	for i in range(RunState.DIFFICULTIES.size()):
		var level: Dictionary = RunState.DIFFICULTIES[i]
		var btn := UI.option(_levels,_select_difficulty.bind(i))
		var inside := UI.interior(btn)
		btn.size_flags_vertical = Control.SIZE_FILL
		btn.custom_minimum_size.y = 104
		var col := UI.column(inside,true)
		UI.text(col,level.name,20,Kit.TEXT,true)
		UI.text(col,"Враги  %d%%" % roundi(level.power*100),16,Kit.MUTED)
		inside.add_child(Kit.picture("icons","coins"))
		UI.text(inside,"+%d" % RunState.wave_reward(RunState.wave,i),20,Kit.GOLD,true)
		btn.tooltip_text = "Здоровье и урон врагов: %d%%. Награда за победу: %d золота." % [roundi(level.power*100),RunState.wave_reward(RunState.wave,i)]
		_difficulty_buttons.append(btn)
	UI.text(_levels,"Процент показывает здоровье и урон врагов. Золото начисляется за победу.",16,Kit.MUTED).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_orders = UI.stack(left,7)
	_orders.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UI.text(_orders,"Подкрепления",24,Kit.TEXT,true)
	_musters_label = UI.text(_orders,"",16,Kit.MUTED)
	_orders.add_child(Kit.separator())
	_cost_summary = UI.text(_orders,"",16,Kit.GOLD)
	_reserve = RunState.ribbon.duplicate()
	for id in _reserve:
		if _choices.has(id):
			continue
		var effect := _summon_system.reinforcement(id)
		if effect.is_empty():
			continue
		var name_text: String = BalanceData.ally_data(effect.units[0]).name
		var caption := {"guardian":"Рыцари","archer":"Стрелки","healer":"Знахари"}.get(id,name_text) as String
		var detail := "%d бойца" % effect.units.size()
		if effect.units.size() == 1:
			detail = "+%d золота" % effect.gold if effect.gold > 0 else "+%d%% урона" % roundi(effect.damage_bonus*100)
		var choice := UI.option(_orders,_recruit.bind(id))
		var inside := UI.interior(choice)
		var symbol: String = {"guardian":"guard","archer":"marksman","healer":"healer","gold":"income","charge":"fury"}.get(id,"guard")
		var icon := Kit.picture("recruits",symbol,2)
		inside.add_child(icon)
		var col := UI.column(inside,true)
		UI.text(col,caption,20,Kit.TEXT,true)
		UI.text(col,detail,16,Kit.MUTED)
		var stock := UI.column(inside)
		UI.text(stock,"Запас",14,Kit.MUTED)
		var count := UI.text(stock,"",18,Kit.GOLD,true)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_choices[id] = [choice,caption+" · "+detail,count,icon]
	_orders.add_child(Kit.separator())
	_combat = UI.stack(left,16)
	_combat.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UI.text(_combat,"Ход боя",24,Kit.TEXT,true)
	_combat.add_child(Kit.separator())
	_chronicle = UI.text(_combat,"",17,Kit.MUTED)
	_chronicle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chronicle.max_lines_visible = 14
	_combat.hide()
	_report = UI.stack(left,16)
	_report.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_report.hide()
	_slot_summary = UI.text(left,"",19,Kit.TEXT,true)
	_roster = UI.text(left,"",15,Kit.MUTED)
	_roster.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_roster.max_lines_visible = 2
	_hint = UI.text(left,"",15,Kit.GOLD)
	_fight_button = UI.action(left,"Начать бой",_start_battle)
	_fight_button.custom_minimum_size.y = 58
	_fight_button.add_theme_font_override("font",Kit.font())
	_fight_button.add_theme_font_size_override("font_size",22)
	_continue_button = UI.action(left,"Продолжить",_continue)
	_continue_button.visible = false
	_retry_button = UI.action(left,"Второй шанс",_retry_wave)
	_retry_button.visible = false
	var actions := UI.row(left)
	_backpack_button = UI.action(actions,"Рюкзак",_open_backpack)
	_menu_button = UI.action(actions,"Выход",_ask_exit_to_menu)
	var right := UI.stack(main,8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var frame := UI.panel(right,"slate",6)
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var battlefield := UI.stack(frame,0)
	_panorama = UI.Valley.new()
	_panorama.mouse_filter = MOUSE_FILTER_IGNORE
	battlefield.add_child(_panorama)
	var tags := UI.row(_panorama)
	tags.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	tags.offset_left = 12
	tags.offset_right = -12
	tags.offset_top = 12
	_allies_tag = UI.text(UI.panel(tags,"iron",9),"",15,Kit.MUTED)
	UITheme.spacer(tags)
	_enemy_tag = UI.text(UI.panel(tags,"iron",9),"",15,Kit.RED)
	_field = BattleFieldScene.instantiate()
	_field.spell_dropped.connect(_on_spell_dropped)
	battlefield.add_child(_field)
	_spell_hand = SpellHand.new()
	_spell_hand.spell_requested.connect(_on_spell_requested)
	_spell_hand.spell_targeting_started.connect(_on_spell_targeting_started)
	_spell_hand.spell_targeting_finished.connect(_on_spell_targeting_finished)
	right.add_child(_spell_hand)
	resized.connect(_fit_page)
	_page.minimum_size_changed.connect(_fit_page,CONNECT_DEFERRED)
	_fit_page()
	_exit_confirm = ConfirmationDialog.new()
	_exit_confirm.title = "Покинуть кампанию"
	_exit_confirm.dialog_text = "Вернуться в казну?\nТекущий поход будет потерян, а золото не попадёт в казну."
	_exit_confirm.ok_button_text = "Покинуть поход"
	_exit_confirm.cancel_button_text = "Остаться"
	_exit_confirm.confirmed.connect(_exit_to_menu)
	_exit_confirm.canceled.connect(_cancel_exit_to_menu)
	add_child(_exit_confirm)

func _fit_page() -> void:
	# На невысоких экранах сохраняем место под пять карт и избегаем мелких подписей.
	var factor := clampf(size.x / 1360.0,1.0,1.2) if get_window().size.y < 900 else 1.0
	_page.scale = Vector2.ONE * factor
	_page.position = Vector2(12,10) * factor
	_page.size = (size / factor).floor() - Vector2(24,20)
	var compact := size.y / factor < 1000
	_panorama.custom_minimum_size.y = 150 if compact else 232
	for item in _choices.values():
		item[0].custom_minimum_size.y = 62 if compact else 80
		item[3].custom_minimum_size = Vector2(52,52) if compact else Vector2(72,72)

func _unhandled_key_input(event: InputEvent) -> void:
	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F8:
		_open_wave_editor()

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
			if event["kind"] in ["death","summon","revive"]:
				_refresh_army()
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
	UI.text(_report,result_text,26,color,true)
	UI.text(_report,RunState.DIFFICULTIES[RunState.difficulty].name + " волна",18,Kit.TEXT)
	_report.add_child(Kit.separator())
	UI.text(_report,"Время боя   %.1f с" % _battle_result.duration,18)
	UI.text(_report,"Осталось врагов   %d" % _battle_result.remaining_enemies,18)
	_report.add_child(Kit.separator())
	UI.text(_report,"Добыча",22,Kit.TEXT,true)
	UI.text(_report,"Золото   +%d" % gold_delta,18,Kit.GOLD)
	UI.text(_report,"Новых предметов   %d" % RunState.pending_loot.size(),18)
	UI.text(_report,"Спасено вещей   %d" % RunState.loot_report["recovered"].size(),16,Kit.MUTED)
	UI.text(_report,"Потеряно вещей   %d" % RunState.loot_report["lost"].size(),16,Kit.MUTED)
	if _battle_result.victory:
		_add_log("Победа! Награда за волну: +%d золота." % gold_delta)
	else:
		_add_log("%s. Поход завершён." % _battle_result.reason)
	_add_log("Добыча: %d • сохранено вещей погибших: %d • потеряно: %d" % [RunState.pending_loot.size(), RunState.loot_report["recovered"].size(), RunState.loot_report["lost"].size()])
	_continue_button.text = "Разобрать добычу  ·  %d" % RunState.pending_loot.size()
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
	var phase := _phase_before_exit if _phase == "exit_prompt" else _phase
	var phase_index: int = {"difficulty":0,"muster":1,"battle":2,"resolving":2,"result":3}.get(phase,0)
	_hud.set_phase(phase_index)
	_hud.refresh()
	_levels.visible = phase == "difficulty"
	_orders.visible = phase == "muster"
	_combat.visible = phase in ["battle","resolving"]
	_report.visible = phase == "result"
	if _report.visible:
		_hud.set_earned(RunState.history.back()["reward_delta"])
	for btn in _difficulty_buttons:
		btn.disabled = _phase != "difficulty"
	if phase == "difficulty":
		_hud.set_status("Выбор сложности")
	elif phase == "muster":
		_hud.set_status("Подготовка  ·  " + RunState.DIFFICULTIES[RunState.difficulty].name)
	_musters_label.text = "Осталось призывов   %d / %d" % [RunState.musters_left,RunState.max_musters_per_wave()]
	_refresh_army()
	var cost := RunState.next_muster_cost()
	_cost_summary.text = "Бесплатный призыв" if cost == 0 else "Стоимость призыва  ·  %d золота" % cost
	if phase != "muster":
		_cost_summary.text = "Призыв завершён"
	_hint.visible = phase == "muster"
	_hint.text = "Последний призыв начнёт бой." if RunState.gold >= cost else "Недостаточно золота. Начните бой."
	for id in _choices:
		var btn: Button = _choices[id][0]
		_choices[id][2].text = str(_reserve.count(id))
		btn.disabled = _phase != "muster" or RunState.musters_left <= 0 or RunState.gold < cost or not _reserve.has(id)
		btn.modulate = Color(0.67,0.73,0.8) if btn.disabled else Color.WHITE
	_fight_button.visible = phase == "muster"
	_fight_button.disabled = _phase != "muster"
	_spell_hand.set_battle_active(_phase == "battle" and _battle_active)
	_field.accept_spell_drops = _phase == "battle" and _battle_active
	_backpack_button.visible = _can_edit_wave()
	_backpack_button.text = "Рюкзак  %d" % RunState.backpack.size()
	_menu_button.disabled = _phase in ["resolving", "exit_prompt"]

func _add_log(text: String) -> void:
	_events.append(text)
	while _events.size() > 3:
		_events.pop_front()
	_chronicle.text = "\n\n".join(_events)

func _refresh_army() -> void:
	var members := {}
	for ally in _allies:
		if ally.is_alive():
			members[ally.data.display_name] = int(members.get(ally.data.display_name,0))+1
	var counts := PackedStringArray()
	var total := 0
	for key in members:
		counts.append("%s ×%d" % [key,members[key]])
		total += members[key]
	_slot_summary.text = "В строю  ·  %d" % total
	_roster.text = "   ".join(counts)
	_roster.visible = not counts.is_empty()
	_allies_tag.text = "ВАШ ОТРЯД   %d" % total
	_enemy_tag.text = "ПРОТИВНИКИ   %d" % _enemies.filter(func(e): return e.is_alive()).size()
	for enemy in _enemies:
		if enemy.data.is_boss and enemy.is_alive():
			_enemy_tag.text = str(enemy.data.display_name).to_upper()
			break

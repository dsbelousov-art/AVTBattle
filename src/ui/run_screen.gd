extends Control

const BattleHud = preload("battle_hud.gd")
const BattleFieldScene := preload("res://scenes/components/battle_field.tscn")

var _summon_system := SummonSystem.new()
var _wave_system := WaveSystem.new()
var _army_save := ArmySaveSystem.new()
var _loot_system := LootSystem.new()
var _magic := MagicSystem.new(false)
var _hud: BattleHud
var _field: Control
var _audio: BattleAudio
var _spell_hand: SpellHand
const Grid = preload("strongholds/ribbon_grid.gd")
var _drum: Grid
var _ribbon := preload("../systems/ribbon_system.gd").new()
var _redraw_buttons: Array[Button] = []
var _spinning := false
var _outcome := "Три в ряд по любой прямой"

var _pull_start := 0.0
var _confirm_recruit: Button
var _fight_button: Button
const Kit = preload("strongholds/kit.gd")
const UI = preload("strongholds/campaign.gd")
var _page: VBoxContainer
var _cabinet_slot: Control
var _cabinet: PanelContainer
var _levels: HBoxContainer
var _actions: HBoxContainer
const Gates = preload("strongholds/gates.gd")
var _runes: Array[TextureRect] = []
const Trim = preload("strongholds/battle_trim.gd")
const Meadow = preload("strongholds/meadow.gd")
var _wave_editor: WaveEditor
var _continue_button: Button
var _retry_button: Button
var _backpack_button: Button
var _menu_button: Button
var _exit_confirm: ConfirmationDialog
var _phase_before_exit: String = ""
var _battle_active_before_exit: bool = false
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

func _build_ui() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_audio = BattleAudio.new()
	add_child(_audio)
	var background := ColorRect.new()
	background.color = Color("#302231")
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page = VBoxContainer.new()
	_page.add_theme_constant_override("separation",9)
	add_child(_page)
	_hud = BattleHud.new()
	_page.add_child(_hud)
	var main := UI.row(_page,1)
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Единая планка проходит за обеими опорами Врат и под всеми картами.
	var rail := Trim.trim("rail")
	main.draw.connect(func(): main.draw_style_box(rail,Rect2(18,main.size.y-1,main.size.x-18,13)))
	_cabinet_slot = Control.new()
	main.add_child(_cabinet_slot)
	_cabinet = PanelContainer.new()
	_cabinet_slot.add_child(_cabinet)
	var cabinet := Trim.trim("cabinet")
	cabinet.content_margin_top = 173
	cabinet.content_margin_left = 28
	cabinet.content_margin_right = 28
	cabinet.content_margin_bottom = 19
	_cabinet.add_theme_stylebox_override("panel",cabinet)
	var left := UI.stack(_cabinet,8)
	var orders := UI.stack(left,2)
	orders.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var reels := Control.new()
	reels.custom_minimum_size.y = 312
	reels.size_flags_vertical = Control.SIZE_EXPAND_FILL
	orders.add_child(reels)
	_drum = Grid.new()
	reels.add_child(_drum)
	_drum.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Шаг 87 соответствует центрам барабанов. По краям оставляем место под заклёпки.
	var columns := UI.row(orders,17)
	columns.alignment = BoxContainer.ALIGNMENT_CENTER
	var studs := Trim.trim("studs")
	columns.draw.connect(func(): columns.draw_style_box(studs,Rect2(-28,7,316,40)))
	for i in 3:
		var button := Gates.button(columns,"redraw","Бесплатно перекрутить столбец %d" % (i+1),_spin.bind(i))
		button.custom_minimum_size = Vector2(70,51)
		button.mouse_entered.connect(_highlight.bind(i))
		button.mouse_exited.connect(_highlight.bind(-1))
		button.focus_entered.connect(_highlight.bind(i))
		button.focus_exited.connect(_highlight.bind(-1))
		_redraw_buttons.append(button)
	var runes := UI.row(orders,16)
	runes.custom_minimum_size.y = 58
	runes.alignment = BoxContainer.ALIGNMENT_CENTER
	var chain := Trim.trim("chain")
	runes.draw.connect(func(): runes.draw_style_box(chain,Rect2(22,4,runes.size.x-44,51)))
	for i in 4:
		_runes.append(Gates.picture(runes,"lock",Vector2(48,49)))
	var handle := UI.stack(reels,0)
	handle.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	handle.offset_left = -3
	handle.offset_right = 36
	handle.offset_top = -85
	handle.offset_bottom = 85
	handle.z_index = 2
	_confirm_recruit = Gates.button(handle,"lever","",_spin)
	_confirm_recruit.custom_minimum_size = Vector2(39,170)
	_confirm_recruit.gui_input.connect(_pull_lever)
	_menu_button = _hud.build_controls(_ask_exit_to_menu)
	var footer := UI.stack(left,8)
	footer.custom_minimum_size.x = 250
	footer.size_flags_horizontal = SIZE_SHRINK_CENTER
	_backpack_button = _hud.build_wave_panel(footer,_open_backpack,_open_wave_editor)
	_actions = UI.row(footer,6)
	_actions.custom_minimum_size.y = 67
	_fight_button = Gates.button(_actions,"fight","Начать бой",_start_battle)
	_fight_button.size_flags_horizontal = SIZE_EXPAND_FILL
	# Острые концы в атласе выходят за видимый кант прямоугольной рамки.
	for state in ["normal","disabled","focus","pressed","hover","hover_pressed"]:
		var style := _fight_button.get_theme_stylebox(state) as StyleBoxTexture
		style.expand_margin_left = -1
		style.expand_margin_right = -2
	_continue_button = UI.action(_actions,"Продолжить",_continue)
	_retry_button = UI.action(_actions,"Второй шанс",_retry_wave)
	_retry_button.add_theme_font_size_override("font_size",14)
	for btn in [_continue_button,_retry_button]:
		btn.custom_minimum_size.x = 0
		btn.hide()
		Trim.action(btn)
	var right := UI.stack(main,7)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var battlefield := Meadow.new()
	right.add_child(battlefield)
	_field = BattleFieldScene.instantiate()
	_field.spell_dropped.connect(_on_spell_dropped)
	battlefield.add_child(_field)
	_field.texture_filter = TEXTURE_FILTER_NEAREST
	_field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_field.offset_left = 16
	_field.offset_right = -16
	_field.offset_bottom = -48
	battlefield.resized.connect(func():
		_field.offset_top = roundf(minf((battlefield.size.x-30)*0.18,(battlefield.size.y-20)*0.36))+10
	)
	_build_difficulty(battlefield)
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

func _build_difficulty(battlefield: Control) -> void:
	# Выбор занимает полосу неба и не участвует в раскладке Врат.
	_levels = UI.row(battlefield,12)
	_levels.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_levels.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_levels.position.y = 34
	for i in RunState.DIFFICULTIES.size():
		var level: Dictionary = RunState.DIFFICULTIES[i]
		var power := roundi(level.power*100)
		var reward := RunState.wave_reward(RunState.wave,i)
		var btn := UI.option(_levels,_select_difficulty.bind(i))
		Trim.action(btn)
		btn.custom_minimum_size = Vector2(260,84)
		var inside := UI.interior(btn)
		inside.add_theme_constant_override("separation",10)
		Gates.picture(inside,"rune%d"%i,Vector2(50,50))
		var col := UI.column(inside,true)
		UI.text(col,level.name,20,Gates.IVORY,true)
		var details := UI.row(col,6)
		details.mouse_filter = MOUSE_FILTER_IGNORE
		UI.text(details,"Враги %d%%" % power,16,Kit.MUTED)
		Gates.picture(details,"coins",Vector2(26,24))
		UI.text(details,str(reward),17,Kit.GOLD,true)
		btn.tooltip_text = "Здоровье и урон врагов: %d%%. Награда за победу: %d золота." % [power,reward]
		_difficulty_buttons.append(btn)

func _fit_page() -> void:
	var factor := minf(size.x/1672.0,size.y/941.0)
	if factor <= 0:
		return
	_page.scale = Vector2.ONE * factor
	_page.position = Vector2(10,2) * factor
	_page.size = (size / factor).floor() - Vector2(16,18)
	# Боковая панель доходит до нижнего канта под картами.
	var height := _page.size.y - _hud.get_combined_minimum_size().y - _page.get_theme_constant("separation") + 12
	var zoom := clampf(height/879.0,1.0,1.42)
	_cabinet_slot.custom_minimum_size.x = ceilf(316*zoom)
	_hud.set_tools_width(_cabinet_slot.custom_minimum_size.x)
	_cabinet.scale = Vector2.ONE * zoom
	# Ось верхнего канта проходит на 9-м пикселе Врат и на 5-м пикселе поля.
	_cabinet.position.y = 5.0 - 9.0 * zoom
	_cabinet.size = Vector2(316,floorf((height-_cabinet.position.y+6*(zoom-1.0))/zoom))

func _highlight(column: int) -> void:
	_drum.highlight = column if column >= 0 and not _redraw_buttons[column].disabled else -1

func _pull_lever(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		if _confirm_recruit.button_pressed and event.position.y > _pull_start + 24:
			_spin()
	elif event is InputEventMouseButton and event.pressed:
		_pull_start = event.position.y

func _spin(column := -1) -> void:
	if _phase != "muster" or _spinning or not _ribbon.spin(column):
		return
	_spinning = true
	_refresh_controls()
	await _drum.animate(_ribbon.result, _ribbon.awarded, column)
	var effects := _summon_system.resolve_lines(_ribbon.awarded)
	_allies.append_array(_summon_system.create_allies(effects.units, _allies))
	_field.set_units(_allies, _enemies)
	_outcome = "Нет новых линий" if column >= 0 else "Нет совпадений"
	if not _ribbon.awarded.is_empty():
		_outcome = "Линий %d  ·  +%d в строй" % [_ribbon.awarded.size(),effects.units.size()]
		if effects.gold:
			_outcome += "  +%d зол." % effects.gold
		if effects.damage_bonus:
			_outcome += "  +%d%% урона" % roundi(effects.damage_bonus*100)
	_spinning = false
	_refresh_controls()

func _unhandled_key_input(event: InputEvent) -> void:
	if not OS.is_debug_build() or not event is InputEventKey:
		return
	if not event.pressed or event.echo:
		return
	var edit_wave: bool = event.is_command_or_control_pressed() and event.physical_keycode == KEY_E
	if (event.keycode == KEY_F8 or edit_wave) and _can_edit_wave():
		get_viewport().set_input_as_handled()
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

func _start_battle() -> void:
	if _spinning or _phase != "muster" or RunState.difficulty < 0:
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
	_refresh_controls()

func _process(delta: float) -> void:
	if not _battle_active or _battle == null:
		return
	var battle_speed := _battle_time_scale()
	if _field.battle_time_scale != battle_speed:
		_field.battle_time_scale = battle_speed
	_accumulator += delta * battle_speed
	var tick := float(BalanceData.get_data()["battle"]["tick_seconds"])
	while _accumulator >= tick and not _battle.finished:
		_battle.step(tick)
		_accumulator -= tick
		_flush_battle_events()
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
	_hud.set_earned(gold_delta)
	_refresh_controls()

func _on_spell_targeting_started(index: int) -> void:
	if _phase != "battle" or index < 0 or index >= RunState.spell_hand.size():
		return
	_awaiting_spell_target = true
	_hud.set_targeting_speed(_battle_time_scale())

func _on_spell_targeting_finished(_index: int) -> void:
	_awaiting_spell_target = false
	_hud.set_targeting_speed(0)

func _on_spell_requested(index: int) -> void:
	if _phase != "battle" or index < 0 or index >= RunState.spell_hand.size():
		return
	var data := MagicSystem.spell_data(str(RunState.spell_hand[index]["id"]))
	if data.get("type", "") == "target":
		_awaiting_spell_target = false
		return
	_awaiting_spell_target = false
	_cast_spell(index)

func _on_spell_dropped(index: int, logical_position: Vector2) -> void:
	if _phase == "battle":
		_awaiting_spell_target = false
		_cast_spell(index, logical_position)

func _flush_battle_events() -> void:
	_spell_hand.update_revive(_battle)
	for event in _battle.drain_events():
		_field.handle_event(event)
		_audio.handle_event(event)
		if event["kind"] != "attack":
			_events.append(event["text"])
			if _events.size() > 3:
				_events.pop_front()

func _cast_spell(index: int, target: Vector2 = Vector2.INF) -> void:
	var result := _magic.use_spell(index, _battle, target)
	if result["success"]:
		_flush_battle_events()
		_field.sync_units()
	_refresh_controls()

func _continue() -> void:
	if _phase != "result":
		return
	if _battle_result.victory:
		GameState.show_loot()
	else:
		GameState.finish_campaign()

func _retry_wave() -> void:
	if _phase != "result" or _battle_result.victory or not RunState.retry_wave():
		return
	_retry_button.visible = false
	GameState.show_run()

func _open_backpack() -> void:
	if _can_edit_wave():
		GameState.show_loot(true)

func _ask_exit_to_menu() -> void:
	if _spinning or _phase in ["resolving", "exit_prompt"]:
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
	for btn in _difficulty_buttons:
		btn.disabled = _phase != "difficulty"
	var cost := RunState.next_muster_cost()
	var capacity := RunState.max_musters_per_wave()
	for i in _runes.size():
		var state := "spent" if i < capacity - RunState.musters_left else "lit"
		_runes[i].texture = Gates.texture("lock" if i >= capacity else state)
	_drum.tooltip_text = _drum.rules + "\n" + _outcome
	_highlight(-1)
	for button in _redraw_buttons:
		button.disabled = _spinning or _phase != "muster" or _ribbon.result == null or _ribbon.redraws_left == 0
	_confirm_recruit.disabled = _spinning or _phase != "muster" or RunState.musters_left <= 0 or RunState.gold < cost
	_confirm_recruit.tooltip_text = "Крутить бесплатно" if cost == 0 else "Крутить за %d золота" % cost
	if phase == "difficulty":
		_confirm_recruit.tooltip_text = "Выберите сложность над полем боя"
	elif RunState.musters_left <= 0:
		_confirm_recruit.tooltip_text = "Призывы закончились"
	elif RunState.gold < cost:
		_confirm_recruit.tooltip_text = "Не хватает %d золота" % (cost-RunState.gold)
	_fight_button.visible = phase != "result"
	_continue_button.visible = phase == "result"
	_retry_button.visible = phase == "result" and not _battle_result.victory and RunState.can_retry_wave()
	if phase == "result":
		_continue_button.text = "Разобрать добычу" if _battle_result.victory else "К итогам"
		_continue_button.disabled = _phase != "result"
		_retry_button.disabled = _phase != "result"
	_fight_button.disabled = _spinning or _phase != "muster"
	_spell_hand.set_battle_active(_phase == "battle" and _battle_active)
	_field.accept_spell_drops = _phase == "battle" and _battle_active
	_backpack_button.disabled = not _can_edit_wave()
	_backpack_button.text = "Рюкзак  %d" % RunState.backpack.size()
	_menu_button.disabled = _spinning or _phase in ["resolving", "exit_prompt"]

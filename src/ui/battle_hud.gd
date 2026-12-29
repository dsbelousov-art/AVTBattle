extends PanelContainer

const Kit = preload("strongholds/kit.gd")
const UI = preload("strongholds/campaign.gd")
const Gates = preload("strongholds/gates.gd")
const Trim = preload("strongholds/battle_trim.gd")
var _gold: Label
var _wave: Label
var _reward: Label
var _price: Label
var _tool_slot: MarginContainer
var _tools: HBoxContainer
var _sound: Button
var _bar: HBoxContainer
var _phase := 0
var _track := Trim.trim("phase")
var _current := Trim.trim("current")
var _joint := Trim.trim("joint")
var _phases: Array[Label] = []
var _chest: TextureRect
var _difficulty: TextureRect
var _earned := -1

func _ready() -> void:
	add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	var row := UI.row(self,8)
	_tool_slot = MarginContainer.new()
	row.add_child(_tool_slot)
	_tools = UI.row(_tool_slot,10)
	_tools.alignment = BoxContainer.ALIGNMENT_CENTER
	_bar = UI.row(row,0)
	_bar.size_flags_horizontal = SIZE_EXPAND_FILL
	_bar.draw.connect(_draw_track)
	for title in ["I    СЛОЖНОСТЬ","II    ПРИЗЫВ","III    СРАЖЕНИЕ","IV    РЕЗУЛЬТАТ"]:
		var label := UI.text(_bar,title,20)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		label.custom_minimum_size.y = 46
		_phases.append(label)

func set_tools_width(width: float) -> void:
	_tool_slot.custom_minimum_size.x = width
	# Центр капюшона в атласе — x = 165 при ширине корпуса 316.
	_tool_slot.add_theme_constant_override("margin_left",roundi(width * (2.0 * 165 / 316 - 1.0)))

func build_controls(leave: Callable) -> Button:
	var exit := Gates.button(_tools,"exit","Выход в меню",leave)
	var options := AcceptDialog.new()
	options.title = "Настройки звука"
	add_child(options)
	var volume := HSlider.new()
	volume.custom_minimum_size = Vector2(280,44)
	volume.value = db_to_linear(AudioServer.get_bus_volume_db(0))*100
	volume.value_changed.connect(func(value: float): AudioServer.set_bus_volume_db(0,linear_to_db(maxf(value/100,0.0001))))
	options.add_child(volume)
	var settings := Gates.button(_tools,"settings","Громкость",options.popup_centered)
	_sound = Gates.button(_tools,"sound","",_toggle_sound)
	for button in [exit,settings,_sound]:
		button.custom_minimum_size = Vector2(66,47)
	_refresh_sound()
	return exit

func build_wave_panel(left: Control, open_backpack: Callable, edit_wave: Callable) -> Button:
	var panel := PanelContainer.new()
	var plaque := Trim.trim("button")
	plaque.set_content_margin_all(9)
	panel.add_theme_stylebox_override("panel",plaque)
	left.add_child(panel)
	var stack := UI.stack(panel,4)
	panel.custom_minimum_size.y = 116
	stack.alignment = BoxContainer.ALIGNMENT_CENTER

	var line := UI.row(stack,10)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.custom_minimum_size.y = 45
	_difficulty = Gates.picture(line,"rune0",Vector2(45,45))
	_difficulty.mouse_filter = MOUSE_FILTER_STOP
	_wave = UI.text(line,"",20,Gates.IVORY,true)
	if OS.is_debug_build():
		_wave.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				edit_wave.call()
		)
	stack.add_child(Kit.separator())
	var wallet := UI.row(stack,5)
	Gates.picture(wallet,"coins",Vector2(35,34))
	_gold = UI.text(wallet,"",21,Gates.IVORY,true)
	_price = UI.text(wallet,"",16,Kit.GOLD,true)
	_price.mouse_filter = MOUSE_FILTER_STOP
	_price.tooltip_text = "Стоимость следующей крутки"
	var space := Control.new()
	space.size_flags_horizontal = SIZE_EXPAND_FILL
	wallet.add_child(space)
	var divider := Kit.separator()
	divider.custom_minimum_size.y = 23
	divider.size_flags_vertical = SIZE_SHRINK_CENTER
	wallet.add_child(divider)
	_reward = UI.text(wallet,"",21,Gates.IVORY,true)
	_reward.custom_minimum_size.x = 48
	_reward.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_chest = Gates.picture(wallet,"closed",Vector2(43,43))
	_chest.mouse_filter = MOUSE_FILTER_STOP
	_chest.tooltip_text = "Награда за победу"
	var backpack := UI.action(stack,"Рюкзак",open_backpack)
	backpack.icon = preload("res://assets/strongholds/backpack.png")
	backpack.expand_icon = true
	backpack.add_theme_constant_override("icon_max_width",32)
	backpack.add_theme_color_override("icon_disabled_color",Color(0.82,0.78,0.8))
	backpack.alignment = HORIZONTAL_ALIGNMENT_LEFT
	backpack.add_theme_constant_override("h_separation",10)
	backpack.add_theme_font_size_override("font_size",19)
	backpack.custom_minimum_size.y = 45
	backpack.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for state in ["normal","disabled","focus","pressed","hover","hover_pressed"]:
		var row := StyleBoxFlat.new()
		row.content_margin_left = 47
		row.bg_color = Color.TRANSPARENT
		if state in ["hover","focus"]:
			row.bg_color = Color("#ffc37820")
		elif state in ["pressed","hover_pressed"]:
			row.bg_color = Color("#11081560")
		backpack.add_theme_stylebox_override(state,row)
	var separator := Kit.separator()
	backpack.add_child(separator)
	separator.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	EventBus.gold_changed.connect(func(_value: int): refresh())
	EventBus.wave_changed.connect(func(_value: int): refresh())
	refresh()
	return backpack

func refresh() -> void:
	if _earned < 0:
		_gold.text = str(RunState.gold)
		_reward.text = str(RunState.wave_reward(RunState.wave)) if RunState.difficulty >= 0 else "—"
	var cost := RunState.next_muster_cost()
	_price.visible = _phase == 1 and cost > 0 and RunState.musters_left > 0
	_price.text = "−%d" % cost
	_price.add_theme_color_override("font_color",Color.SALMON if RunState.gold < cost else Kit.GOLD)
	_gold.add_theme_font_size_override("font_size",16 if RunState.gold >= 1000 else 21)
	if OS.is_debug_build():
		var editable := _phase < 2 and RunState.musters_left == RunState.max_musters_per_wave()
		_wave.mouse_filter = MOUSE_FILTER_STOP if editable else MOUSE_FILTER_IGNORE
		_wave.mouse_default_cursor_shape = CURSOR_POINTING_HAND if editable else CURSOR_ARROW
		_wave.tooltip_text = "Состав волны (F8)" if editable else ""
	_wave.text = "Волна %d из %d" % [RunState.wave,BalanceData.campaign_waves()]
	_difficulty.visible = RunState.difficulty >= 0
	if _difficulty.visible:
		var level: Dictionary = RunState.DIFFICULTIES[RunState.difficulty]
		_difficulty.texture = Gates.texture("rune%d"%RunState.difficulty)
		_difficulty.tooltip_text = "%s · Здоровье и урон врагов %d%%" % [level.name,roundi(level.power*100)]

func set_targeting_speed(speed: float) -> void:
	_phases[2].text = "ВЫБЕРИТЕ ЦЕЛЬ  ·  %.2f×" % speed if speed > 0 else "III    СРАЖЕНИЕ"

func _draw_track() -> void:
	# Общая основа с двумя внешними наконечниками. На стыке рисуем одну перемычку.
	var extent := _bar.size
	_bar.draw_style_box(_track,Rect2(Vector2.ZERO,extent))
	var pitch := extent.x / _phases.size()
	for i in range(1,_phases.size()):
		if i != _phase and i != _phase+1:
			_bar.draw_style_box(_joint,Rect2(roundf(i*pitch)-12,0,24,extent.y))
	var left := maxf(0,roundf(_phase*pitch)-16)
	var right := minf(extent.x,roundf((_phase+1)*pitch)+16)
	_bar.draw_style_box(_current,Rect2(left,0,right-left,extent.y))

func set_phase(index: int) -> void:
	if index != 2:
		set_targeting_speed(0)
	_phase = index
	_bar.queue_redraw()
	for i in range(_phases.size()):
		_phases[i].add_theme_color_override("font_color",Gates.PLUM if i == index else Gates.IVORY)

func _toggle_sound() -> void:
	AudioServer.set_bus_mute(0,not AudioServer.is_bus_mute(0))
	_refresh_sound()

func _refresh_sound() -> void:
	var muted := AudioServer.is_bus_mute(0)
	_sound.modulate = Color.GRAY if muted else Color.WHITE
	_sound.tooltip_text = "Включить звук" if muted else "Выключить звук"

func set_earned(amount: int) -> void:
	if _earned >= 0:
		return
	_earned = amount
	_chest.texture = Gates.texture("open" if amount > 0 else "closed")
	_reward.text = "0"
	if amount <= 0:
		return
	var balance := RunState.gold
	var coins := Gates.picture(_chest,"coins",Vector2(30,26))
	coins.set_as_top_level(true)
	coins.size = coins.custom_minimum_size
	coins.scale = get_global_transform().get_scale()
	coins.position = _chest.get_global_rect().get_center()
	var transfer := create_tween().set_parallel()
	transfer.tween_property(coins,"position",_gold.get_global_rect().get_center(),0.85)
	transfer.tween_method(func(left: int):
		_gold.text = str(balance-left)
		_reward.text = str(left)
	,amount,0,0.85)
	transfer.chain().tween_callback(coins.queue_free)

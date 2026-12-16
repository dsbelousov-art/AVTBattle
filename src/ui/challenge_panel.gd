extends PanelContainer

signal challenge_selected(fee: int)

var _buttons: Array = []
var _locked: bool = false
var _row: HBoxContainer

func _ready() -> void:
	add_theme_stylebox_override("panel", UITheme.style(UITheme.PANEL))
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	add_child(content)
	content.add_child(UITheme.label("ВЫБОР ВЫЗОВА", 12, UITheme.MUTED))
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 10)
	content.add_child(_row)
	UITheme.ornament(self)
	rebuild()

func rebuild() -> void:
	for child in _row.get_children():
		_row.remove_child(child)
		child.queue_free()
	_buttons.clear()
	var reward: int = RunState.wave_reward(RunState.wave)
	_add_option(0, 1, reward, 1.0)
	for challenge in BalanceData.get_data()["challenges"]:
		_add_option(int(challenge["fee"]), int(challenge["multiplier"]), reward, float(challenge.get("enemy_power", 1.0)))

func _add_option(fee: int, multiplier: int, reward: int, power: float) -> void:
	var free_reward := floori(float(reward) * float(BalanceData.get_data()["run"]["free_reward_multiplier"]))
	var free_percent := int(float(BalanceData.get_data()["run"]["free_reward_multiplier"]) * 100.0)
	var title := "0  •  %d%%" % free_percent if fee == 0 else "%d  •  ×%d" % [fee, multiplier]
	var reward_text := "НАГРАДА  %d" % free_reward if fee == 0 else "НАГРАДА  %d + ВЗНОС" % (reward * multiplier)
	var risk := "БЕЗ УСИЛЕНИЯ" if is_equal_approx(power, 1.0) else "ВРАГИ  +%d%%" % roundi((power - 1.0) * 100.0)
	var option := UITheme.button("", UITheme.GOLD)
	option.custom_minimum_size.y = 84
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option.disabled = _locked or fee > RunState.gold
	option.modulate = Color(1, 1, 1, 0.55) if option.disabled else Color.WHITE
	option.set_meta("fee", fee)
	option.pressed.connect(func() -> void: challenge_selected.emit(fee))
	_row.add_child(option)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 6)
	margin.add_theme_constant_override("margin_right", 6)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	option.add_child(margin)
	var content := VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 2)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(content)
	var title_label := UITheme.heading(title, 19, UITheme.GOLD if multiplier > 1 else UITheme.TEXT)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(title_label)
	var reward_label := UITheme.label(reward_text, 10, UITheme.MUTED)
	reward_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reward_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(reward_label)
	var risk_label := UITheme.label(risk, 10, UITheme.RED if power > 1.0 else UITheme.MUTED)
	risk_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	risk_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(risk_label)
	_buttons.append(option)

func lock() -> void:
	_locked = true
	for option in _buttons:
		var selected := int(option.get_meta("fee", -1)) == RunState.fee
		UITheme.select_button(option, selected)
		option.disabled = true
		option.modulate = Color.WHITE if selected else Color(1, 1, 1, 0.55)

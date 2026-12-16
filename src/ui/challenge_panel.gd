extends PanelContainer

signal challenge_selected(fee: int)

var _buttons: Array = []
var _locked: bool = false
var _row: HBoxContainer

func _ready() -> void:
	add_theme_stylebox_override("panel", UITheme.style(UITheme.PANEL))
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 10)
	add_child(_row)
	rebuild()

func rebuild() -> void:
	for child in _row.get_children():
		child.queue_free()
	_buttons.clear()
	var title := UITheme.label("ВЫЗОВ", 12, UITheme.MUTED)
	_row.add_child(title)
	var reward := BalanceData.wave_reward(RunState.wave)
	_add_option(0, 1, reward, 1.0)
	for challenge in BalanceData.get_data()["challenges"]:
		_add_option(int(challenge["fee"]), int(challenge["multiplier"]), reward, float(challenge.get("enemy_power", 1.0)))

func _add_option(fee: int, multiplier: int, reward: int, power: float) -> void:
	var free_reward := floori(float(reward) * float(BalanceData.get_data()["run"]["free_reward_multiplier"]))
	var free_percent := int(float(BalanceData.get_data()["run"]["free_reward_multiplier"]) * 100.0)
	var risk := "" if is_equal_approx(power, 1.0) else "\nВраги +%d%%" % roundi((power - 1.0) * 100.0)
	var text := "БЕСПЛАТНО  •  %d%%\nНаграда %d" % [free_percent, free_reward] if fee == 0 else "%d  •  ×%d\nНаграда %d + взнос%s" % [fee, multiplier, reward * multiplier, risk]
	var option := UITheme.button(text, UITheme.GOLD if multiplier == 1 else UITheme.BLUE)
	option.add_theme_font_size_override("font_size", 14)
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option.disabled = _locked or fee > RunState.gold
	option.pressed.connect(func() -> void: challenge_selected.emit(fee))
	_row.add_child(option)
	_buttons.append(option)

func lock() -> void:
	_locked = true
	for option in _buttons:
		option.disabled = true

extends PanelContainer

var _gold: Label
var _wave: Label
var _challenge: Label
var _ribbon: Label
var _status: Label
var _sound: Button

func _ready() -> void:
	custom_minimum_size.y = 70
	add_theme_stylebox_override("panel", UITheme.style(UITheme.PANEL, UITheme.BORDER, 0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	add_child(row)
	var brand := UITheme.label("♠  КУЗНИЦА ЛЕГЕНД", 23, UITheme.GOLD)
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(brand)
	_status = UITheme.label("ПОДГОТОВКА", 13, UITheme.MUTED)
	row.add_child(_status)
	_sound = UITheme.button("", UITheme.MUTED)
	_sound.custom_minimum_size = Vector2(92, 34)
	_sound.add_theme_font_size_override("font_size", 11)
	_sound.pressed.connect(_toggle_sound)
	row.add_child(_sound)
	_refresh_sound()
	_wave = UITheme.label("", 17)
	row.add_child(_wave)
	_gold = UITheme.label("", 19, UITheme.GOLD)
	row.add_child(_gold)
	_challenge = UITheme.label("", 15, UITheme.MUTED)
	row.add_child(_challenge)
	_ribbon = UITheme.label("", 15, UITheme.MUTED)
	row.add_child(_ribbon)
	EventBus.gold_changed.connect(func(_value: int) -> void: refresh())
	EventBus.wave_changed.connect(func(_value: int) -> void: refresh())
	EventBus.challenge_changed.connect(func(_fee: int, _multiplier: int) -> void: refresh())
	EventBus.ribbon_changed.connect(refresh)
	refresh()

func refresh() -> void:
	if _gold == null:
		return
	_gold.text = "●  %d" % RunState.gold
	_wave.text = "КАМПАНИЯ  •  ВОЛНА %d / %d" % [RunState.wave, BalanceData.campaign_waves()]
	var free_percent := int(float(BalanceData.get_data()["run"]["free_reward_multiplier"]) * 100.0)
	_challenge.text = "Без вызова  •  %d%% награды" % free_percent if RunState.fee == 0 else "Взнос  %d  •  ×%d" % [RunState.fee, RunState.multiplier]
	_ribbon.text = "Лента  %d / %d  •  Армия  %d" % [RunState.ribbon.size(), int(BalanceData.get_data()["run"]["max_ribbon_size"]), RunState.army_roster.size()]

func set_status(text: String, color: Color = UITheme.MUTED) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", color)

func _toggle_sound() -> void:
	var master := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(master, not AudioServer.is_bus_mute(master))
	_refresh_sound()

func _refresh_sound() -> void:
	var enabled := not AudioServer.is_bus_mute(AudioServer.get_bus_index("Master"))
	_sound.text = "♪  ВКЛ" if enabled else "♪  ВЫКЛ"
	_sound.tooltip_text = "Выключить звук" if enabled else "Включить звук"

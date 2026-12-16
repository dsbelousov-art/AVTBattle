extends PanelContainer

var _gold: Label
var _wave: Label
var _challenge: Label
var _ribbon: Label
var _status: Label
var _sound: Button
var _phase_panels: Array = []
var _phase_labels: Array = []

func _ready() -> void:
	custom_minimum_size.y = 108
	add_theme_stylebox_override("panel", UITheme.style(UITheme.PANEL, UITheme.BORDER, 0))
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 6)
	add_child(content)
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 52
	row.add_theme_constant_override("separation", 18)
	content.add_child(row)

	var brand_box := VBoxContainer.new()
	brand_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brand_box.add_theme_constant_override("separation", 0)
	row.add_child(brand_box)
	var brand := UITheme.heading("КУЗНИЦА ЛЕГЕНД", 24, UITheme.GOLD)
	brand_box.add_child(brand)
	_ribbon = UITheme.label("", 10, UITheme.MUTED)
	brand_box.add_child(_ribbon)

	var campaign_box := VBoxContainer.new()
	campaign_box.custom_minimum_size.x = 300
	campaign_box.add_theme_constant_override("separation", 0)
	row.add_child(campaign_box)
	_wave = UITheme.heading("", 18, UITheme.TEXT)
	_wave.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	campaign_box.add_child(_wave)
	_status = UITheme.label("ПОДГОТОВКА", 11, UITheme.MUTED)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	campaign_box.add_child(_status)

	_sound = UITheme.button("", UITheme.MUTED)
	_sound.custom_minimum_size = Vector2(88, 34)
	_sound.add_theme_font_size_override("font_size", 11)
	_sound.pressed.connect(_toggle_sound)
	row.add_child(_sound)
	_refresh_sound()

	var gold_box := VBoxContainer.new()
	gold_box.custom_minimum_size.x = 190
	gold_box.add_theme_constant_override("separation", 0)
	row.add_child(gold_box)
	_gold = UITheme.heading("", 22, UITheme.GOLD)
	_gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gold_box.add_child(_gold)
	_challenge = UITheme.label("", 11, UITheme.MUTED)
	_challenge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gold_box.add_child(_challenge)

	var phases := HBoxContainer.new()
	phases.custom_minimum_size.y = 24
	phases.add_theme_constant_override("separation", 8)
	content.add_child(phases)
	for index in range(4):
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		phases.add_child(panel)
		var label := UITheme.label(["01  ВЫЗОВ", "02  ПРИЗЫВ АРМИИ", "03  АВТОБОЙ", "04  РЕЗУЛЬТАТ"][index], 11)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		panel.add_child(label)
		_phase_panels.append(panel)
		_phase_labels.append(label)
	UITheme.ornament(self)
	EventBus.gold_changed.connect(func(_value: int) -> void: refresh())
	EventBus.wave_changed.connect(func(_value: int) -> void: refresh())
	EventBus.challenge_changed.connect(func(_fee: int, _multiplier: int) -> void: refresh())
	EventBus.ribbon_changed.connect(refresh)
	set_phase(0)
	refresh()

func refresh() -> void:
	if _gold == null:
		return
	_gold.text = "●  %d" % RunState.gold
	_wave.text = "ВОЛНА %d / %d" % [RunState.wave, BalanceData.campaign_waves()]
	var free_percent := int(float(BalanceData.get_data()["run"]["free_reward_multiplier"]) * 100.0)
	_challenge.text = "Без вызова  •  %d%% награды" % free_percent if RunState.fee == 0 else "Взнос  %d  •  ×%d" % [RunState.fee, RunState.multiplier]
	_ribbon.text = "Лента  %d / %d  •  Армия  %d" % [RunState.ribbon.size(), int(BalanceData.get_data()["run"]["max_ribbon_size"]), RunState.army_roster.size()]

func set_status(text: String, color: Color = UITheme.MUTED) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", color)

func set_phase(index: int) -> void:
	for phase in range(_phase_panels.size()):
		var active := phase == index
		var complete := phase < index
		var border := UITheme.SELECTION if active else (UITheme.GREEN.darkened(0.45) if complete else UITheme.BORDER.darkened(0.35))
		var fill := Color(UITheme.SELECTION, 0.20) if active else (Color(UITheme.GREEN, 0.07) if complete else UITheme.INSET)
		_phase_panels[phase].add_theme_stylebox_override("panel", UITheme.style(fill, border, 0))
		_phase_labels[phase].add_theme_color_override("font_color", UITheme.TEXT if active else (UITheme.GREEN if complete else UITheme.MUTED.darkened(0.25)))

func _toggle_sound() -> void:
	var master := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(master, not AudioServer.is_bus_mute(master))
	_refresh_sound()

func _refresh_sound() -> void:
	var enabled := not AudioServer.is_bus_mute(AudioServer.get_bus_index("Master"))
	_sound.text = "♪  ВКЛ" if enabled else "♪  ВЫКЛ"
	_sound.tooltip_text = "Выключить звук" if enabled else "Включить звук"

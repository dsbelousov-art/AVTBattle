extends PanelContainer

const Kit = preload("strongholds/kit.gd")
const UI = preload("strongholds/campaign.gd")
var _gold: Label
var _wave: Label
var _reward: Label
var _status: Label
var _sound: Button
var _phases: Array[Label] = []

func _ready() -> void:
	add_theme_stylebox_override("panel",UI.border("slate",11))
	var row := UI.row(self,18)
	row.add_child(Kit.picture("crest","strongholds",2))
	var content := UI.stack(row,8)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var header := UI.row(content,20)
	header.custom_minimum_size.y = 50
	var brand := UI.text(header,"Кузница легенд",32,Kit.TEXT,true)
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var campaign := UI.column(header,true)
	_wave = UI.text(campaign,"",23,Kit.TEXT,true)
	_status = UI.text(campaign,"",14,Kit.MUTED)
	header.add_child(Kit.picture("recruits","income"))
	var wallet := UI.column(header)
	wallet.custom_minimum_size.x = 186
	_gold = UI.text(wallet,"",23,Kit.TEXT,true)
	_reward = UI.text(wallet,"",15,Kit.GOLD)
	_sound = Kit.button("")
	_sound.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_sound.custom_minimum_size.x = 144
	_sound.pressed.connect(_toggle_sound)
	header.add_child(_sound)
	_refresh_sound()
	var phases := UI.row(content,5)
	for title in ["I    СЛОЖНОСТЬ","II    ПОДКРЕПЛЕНИЯ","III    АВТОБОЙ","IV    РЕЗУЛЬТАТ"]:
		var label := UI.text(phases,title,15)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.custom_minimum_size.y = 28
		_phases.append(label)
	EventBus.gold_changed.connect(func(_value: int) -> void: refresh())
	EventBus.wave_changed.connect(func(_value: int) -> void: refresh())
	refresh()

func refresh() -> void:
	_gold.text = str(RunState.gold)
	_wave.text = "Волна %d из %d" % [RunState.wave,BalanceData.campaign_waves()]
	_reward.text = "За победу  +%d" % RunState.wave_reward(RunState.wave) if RunState.difficulty >= 0 else ""

func set_status(value: String, color: Color = Kit.MUTED) -> void:
	_status.text = value
	_status.add_theme_color_override("font_color",color)

func set_phase(index: int) -> void:
	_status.visible = index != 0
	_reward.visible = index != 0
	for i in range(_phases.size()):
		var box := StyleBoxFlat.new()
		box.bg_color = Color("#29364c") if index==i else Kit.NIGHT
		box.border_color = Kit.GOLD
		box.border_width_bottom = 2 if index==i else 0
		_phases[i].add_theme_stylebox_override("normal",box)
		_phases[i].add_theme_color_override("font_color",Kit.TEXT if i==index else Kit.MUTED)

func _toggle_sound() -> void:
	var master := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(master, not AudioServer.is_bus_mute(master))
	_refresh_sound()

func _refresh_sound() -> void:
	var enabled := not AudioServer.is_bus_mute(AudioServer.get_bus_index("Master"))
	_sound.text = "♪ Звук вкл." if enabled else "♪ Звук выкл."
	_sound.tooltip_text = "Выключить звук" if enabled else "Включить звук"

func set_earned(amount: int) -> void:
	_reward.text = "Получено  +%d" % amount

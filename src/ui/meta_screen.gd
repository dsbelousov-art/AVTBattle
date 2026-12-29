extends Control

var _treasury_label: Label
var _stats_label: Label
var _upgrades_list: VBoxContainer
var _message: Label
var _back_button: Button
var _reset_confirm: ConfirmationDialog

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_refresh()

func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = UITheme.BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 72)
	margin.add_theme_constant_override("margin_right", 72)
	margin.add_theme_constant_override("margin_top", 34)
	margin.add_theme_constant_override("margin_bottom", 30)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 14)
	margin.add_child(page)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 20)
	page.add_child(header)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(preload("strongholds/kit.gd").picture("crest", "strongholds", 2))
	header.add_child(titles)
	titles.add_child(UITheme.label("ВЛАСТЕЛИН ХАОСА", 34, UITheme.GOLD))
	var subtitle := UITheme.label("Ваша воля проникает в мир через разлом. Зовите слуг и искажайте реальность заклинаниями. Оставшееся золото пополнит казну Хаоса.", 14, UITheme.MUTED)
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titles.add_child(subtitle)
	var treasury_box := VBoxContainer.new()
	treasury_box.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_child(treasury_box)
	var treasury_caption := UITheme.label("ДОСТУПНО В КАЗНЕ", 12, UITheme.MUTED)
	treasury_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	treasury_box.add_child(treasury_caption)
	_treasury_label = UITheme.label("", 32, UITheme.GOLD)
	_treasury_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	treasury_box.add_child(_treasury_label)

	_stats_label = UITheme.label("", 13, UITheme.MUTED)
	page.add_child(_stats_label)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(scroll)
	_upgrades_list = VBoxContainer.new()
	_upgrades_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_upgrades_list.add_theme_constant_override("separation", 10)
	scroll.add_child(_upgrades_list)

	_message = UITheme.label("Улучшения покупаются навсегда. Цена следующего уровня указана на кнопке.", 13, UITheme.MUTED)
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(_message)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	page.add_child(buttons)
	_back_button = UITheme.button("К ИТОГАМ КАМПАНИИ", UITheme.BLUE)
	_back_button.custom_minimum_size = Vector2(250, 54)
	_back_button.pressed.connect(func() -> void: GameState.show_game_over())
	buttons.add_child(_back_button)
	var editor := UITheme.button("РЕДАКТОР БАЛАНСА", UITheme.MUTED)
	editor.custom_minimum_size = Vector2(210, 54)
	editor.pressed.connect(func() -> void: GameState.show_balance())
	buttons.add_child(editor)
	var reset := UITheme.button("СБРОСИТЬ ПРОГРЕСС", UITheme.RED)
	reset.custom_minimum_size = Vector2(210, 54)
	reset.pressed.connect(_request_reset)
	buttons.add_child(reset)
	UITheme.spacer(buttons)
	var start := UITheme.button("НАЧАТЬ КАМПАНИЮ  →", UITheme.GREEN)
	start.custom_minimum_size = Vector2(320, 54)
	start.pressed.connect(func() -> void: GameState.start_new_run())
	buttons.add_child(start)

	_reset_confirm = ConfirmationDialog.new()
	_reset_confirm.title = "Сброс мета-прогрессии"
	_reset_confirm.dialog_text = "Обнулить казну, купленные улучшения и статистику кампаний?\nЭто действие нельзя отменить."
	_reset_confirm.ok_button_text = "Сбросить всё"
	_reset_confirm.cancel_button_text = "Отмена"
	_reset_confirm.confirmed.connect(_reset_meta)
	add_child(_reset_confirm)

func _refresh() -> void:
	var meta := GameState.meta_save.load_meta()
	_back_button.visible = RunState.campaign_deposited
	_treasury_label.text = "%d" % int(meta["treasury"])
	_stats_label.text = "Кампаний: %d   •   Побед: %d   •   Лучшая волна: %d   •   Всего внесено в казну: %d" % [
		int(meta["campaigns"]), int(meta["wins"]), int(meta["best_wave"]), int(meta["total_deposited"])
	]
	for child in _upgrades_list.get_children():
		_upgrades_list.remove_child(child)
		child.queue_free()
	var definitions: Dictionary = BalanceData.get_data().get("meta", {}).get("upgrades", {})
	for upgrade_id in definitions:
		_add_upgrade_card(upgrade_id, definitions[upgrade_id], meta)

func _add_upgrade_card(upgrade_id: String, definition: Dictionary, meta: Dictionary) -> void:
	var level := int(meta["upgrades"].get(upgrade_id, 0))
	var max_level := int(definition.get("max_level", 0))
	var costs: Array = definition.get("costs", [])
	var cost := int(costs[level]) if level < costs.size() else -1
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UITheme.style(UITheme.PANEL, UITheme.BORDER, 10))
	_upgrades_list.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	card.add_child(row)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 3)
	row.add_child(text)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 10)
	text.add_child(name_row)
	name_row.add_child(UITheme.label(str(definition.get("name", upgrade_id)), 18, UITheme.TEXT))
	name_row.add_child(UITheme.label("УРОВЕНЬ %d / %d" % [level, max_level], 12, UITheme.GOLD if level < max_level else UITheme.GREEN))
	var description := UITheme.label(str(definition.get("description", "")), 13, UITheme.MUTED)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(description)
	var buy := UITheme.button("МАКСИМУМ" if level >= max_level else "%d ЗОЛОТА" % cost, UITheme.GOLD if level < max_level else UITheme.GREEN)
	buy.custom_minimum_size = Vector2(190, 48)
	buy.disabled = level >= max_level or int(meta["treasury"]) < cost
	buy.pressed.connect(_buy.bind(upgrade_id))
	row.add_child(buy)

func _buy(upgrade_id: String) -> void:
	var result := GameState.meta_save.buy_upgrade(upgrade_id)
	_message.text = str(result["message"])
	_message.add_theme_color_override("font_color", UITheme.GREEN if bool(result["success"]) else UITheme.RED)
	_refresh()

func _request_reset() -> void:
	_reset_confirm.popup_centered()

func _reset_meta() -> void:
	if GameState.reset_meta():
		_message.text = "Мета-прогрессия сброшена: казна, улучшения и статистика обнулены."
	else:
		_message.text = "Не удалось сбросить мета-прогрессию."
	_message.add_theme_color_override("font_color", UITheme.RED)
	_refresh()

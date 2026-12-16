extends Control

const HudScene := preload("res://scenes/components/hud.tscn")
const RibbonEditorScene := preload("res://scenes/components/ribbon_editor.tscn")

var _shop := ShopSystem.new()
var _magic := MagicSystem.new()
var _editor: PanelContainer
var _editor_host: VBoxContainer
var _toggle_ribbon_button: Button
var _ribbon_editor_visible := false
var _offers_row: HBoxContainer
var _spell_offers_row: HBoxContainer
var _spell_title: Label
var _hand_title: Label
var _hand_row: HBoxContainer
var _remove_button: Button
var _refresh_button: Button
var _message: Label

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
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 14)
	margin.add_child(page)
	var hud := HudScene.instantiate()
	page.add_child(hud)
	hud.set_status("МАГАЗИН МЕЖДУ ВОЛНАМИ", UITheme.GOLD)
	var main := HBoxContainer.new()
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 16)
	page.add_child(main)
	_editor_host = VBoxContainer.new()
	_editor_host.custom_minimum_size.x = 470
	_editor_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_editor_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_editor_host.visible = false
	main.add_child(_editor_host)
	_editor = RibbonEditorScene.instantiate()
	_editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_editor.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_editor.symbol_selected.connect(func(_index: int) -> void: _refresh_remove())
	_editor_host.add_child(_editor)
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 510
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 12)
	main.add_child(right)
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 12)
	right.add_child(title_row)
	var title := UITheme.heading("ПРЕДЛОЖЕНИЯ ТОРГОВЦА", 23, UITheme.GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	_toggle_ribbon_button = UITheme.button("ИЗМЕНИТЬ ЛЕНТУ", UITheme.MUTED)
	_toggle_ribbon_button.custom_minimum_size.x = 250
	_toggle_ribbon_button.add_theme_font_size_override("font_size", 12)
	_toggle_ribbon_button.pressed.connect(_toggle_ribbon_editor)
	title_row.add_child(_toggle_ribbon_button)
	var subtitle := UITheme.label("Покупайте символы и заклинания. Модификация ленты открывается отдельно и не занимает место в магазине.", 13, UITheme.MUTED)
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(subtitle)
	_offers_row = HBoxContainer.new()
	_offers_row.add_theme_constant_override("separation", 10)
	right.add_child(_offers_row)
	_refresh_button = UITheme.button("ОБНОВИТЬ 3 ПРЕДЛОЖЕНИЯ  •  5 ЗОЛОТА", UITheme.BLUE)
	_refresh_button.pressed.connect(_refresh_offers)
	right.add_child(_refresh_button)
	var divider := HSeparator.new()
	right.add_child(divider)
	right.add_child(UITheme.label("УСЛУГА: УДАЛЕНИЕ СИМВОЛА", 14, UITheme.MUTED))
	_remove_button = UITheme.button("ВЫБЕРИТЕ СИМВОЛ СЛЕВА", UITheme.RED)
	_remove_button.pressed.connect(_remove)
	right.add_child(_remove_button)
	right.add_child(HSeparator.new())
	_spell_title = UITheme.label("", 14, UITheme.GOLD)
	right.add_child(_spell_title)
	_spell_offers_row = HBoxContainer.new()
	_spell_offers_row.add_theme_constant_override("separation", 6)
	right.add_child(_spell_offers_row)
	var spell_hint := UITheme.label("Пассивные сгорают после боя. Активные сохраняются, пока не применены.", 11, UITheme.MUTED)
	spell_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(spell_hint)
	var hand_panel := UITheme.panel(right)
	var hand_content := VBoxContainer.new()
	hand_content.add_theme_constant_override("separation", 6)
	hand_panel.add_child(hand_content)
	_hand_title = UITheme.label("", 14, UITheme.GOLD)
	hand_content.add_child(_hand_title)
	_hand_row = HBoxContainer.new()
	_hand_row.add_theme_constant_override("separation", 7)
	hand_content.add_child(_hand_row)
	var hand_hint := UITheme.label("Нажмите на карту, чтобы сбросить её без возврата золота.", 11, UITheme.MUTED)
	hand_content.add_child(hand_hint)
	_message = UITheme.label("Покупки необязательны. Золото пригодится для следующего вызова.", 14, UITheme.MUTED)
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_message)
	var next := UITheme.button("К ВОЛНЕ %d  →" % (RunState.wave + 1), UITheme.GREEN)
	next.custom_minimum_size.y = 58
	next.pressed.connect(_next_wave)
	right.add_child(next)

func _toggle_ribbon_editor() -> void:
	_ribbon_editor_visible = not _ribbon_editor_visible
	_editor_host.visible = _ribbon_editor_visible
	_editor.selected_index = -1
	_refresh_remove()
	_refresh_ribbon_toggle()

func _refresh_ribbon_toggle() -> void:
	_toggle_ribbon_button.text = "СКРЫТЬ ЛЕНТУ" if _ribbon_editor_visible else "ЛЕНТА  %d / %d  •  ИЗМЕНИТЬ" % [RunState.ribbon.size(), int(BalanceData.get_data()["run"]["max_ribbon_size"])]

func _refresh() -> void:
	_refresh_ribbon_toggle()
	for child in _offers_row.get_children():
		_offers_row.remove_child(child)
		child.queue_free()
	for index in range(_shop.offers.size()):
		var offer: Dictionary = _shop.offers[index]
		var symbol := RibbonSymbol.new(offer["symbol"])
		var card := VBoxContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_offers_row.add_child(card)
		var icon := UITheme.label(symbol.short, 38, symbol.color)
		icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(icon)
		var name_label := UITheme.label(symbol.display_name, 16)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(name_label)
		var buy := UITheme.button("КУПЛЕНО" if offer["purchased"] else "%d ЗОЛОТА" % int(offer["price"]), symbol.color)
		buy.disabled = offer["purchased"] or RunState.gold < int(offer["price"]) or RunState.ribbon.size() >= int(BalanceData.get_data()["run"]["max_ribbon_size"])
		buy.pressed.connect(_buy.bind(index))
		card.add_child(buy)
	for child in _spell_offers_row.get_children():
		_spell_offers_row.remove_child(child)
		child.queue_free()
	_spell_title.text = "ПРЕДЛОЖЕНИЯ ЗАКЛИНАНИЙ"
	for index in range(_magic.offers.size()):
		var offer: Dictionary = _magic.offers[index]
		var data := MagicSystem.spell_data(offer["spell"])
		var type_name: String = {"passive": "ПАССИВ", "instant": "МГНОВЕННАЯ", "target": "ПОЛЕВАЯ"}.get(data["type"], "")
		var text := "%s\n%s\n%s" % [data["name"], type_name, "КУПЛЕНО" if offer["purchased"] else "%d ЗОЛОТА" % int(offer["price"])]
		var buy := UITheme.button(text, Color(str(data["color"])))
		buy.add_theme_font_size_override("font_size", 11)
		buy.custom_minimum_size = Vector2(112, 82)
		buy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buy.tooltip_text = data["description"]
		buy.disabled = offer["purchased"] or RunState.gold < int(offer["price"]) or RunState.spell_hand.size() >= RunState.max_spell_hand()
		buy.pressed.connect(_buy_spell.bind(index))
		_spell_offers_row.add_child(buy)
	_refresh_hand()
	_refresh_remove()
	_refresh_button.text = "ОБНОВИТЬ 3 ПРЕДЛОЖЕНИЯ  •  %d ЗОЛОТА" % int(BalanceData.get_data()["shop"]["refresh_cost"])
	_refresh_button.disabled = RunState.gold < int(BalanceData.get_data()["shop"]["refresh_cost"])

func _refresh_hand() -> void:
	for child in _hand_row.get_children():
		_hand_row.remove_child(child)
		child.queue_free()
	_hand_title.text = "ТЕКУЩАЯ РУКА  •  %d / %d" % [RunState.spell_hand.size(), RunState.max_spell_hand()]
	for index in range(RunState.max_spell_hand()):
		if index >= RunState.spell_hand.size():
			var empty := UITheme.button("%d\nПУСТО" % (index + 1), UITheme.BORDER)
			empty.custom_minimum_size = Vector2(105, 58)
			empty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			empty.add_theme_font_size_override("font_size", 11)
			empty.disabled = true
			_hand_row.add_child(empty)
			continue
		var entry: Dictionary = RunState.spell_hand[index]
		var data := MagicSystem.spell_data(str(entry["id"]))
		var card := UITheme.button("%s\nСБРОСИТЬ" % data["name"], Color(str(data["color"])))
		card.custom_minimum_size = Vector2(105, 58)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_font_size_override("font_size", 11)
		card.tooltip_text = "%s\nНажмите, чтобы сбросить карту. Золото не возвращается." % data["description"]
		card.pressed.connect(_discard_spell.bind(index))
		_hand_row.add_child(card)

func _refresh_remove() -> void:
	if not _ribbon_editor_visible:
		_remove_button.text = "ОТКРОЙТЕ ЛЕНТУ ДЛЯ УДАЛЕНИЯ СИМВОЛОВ"
		_remove_button.disabled = true
	elif _editor.selected_index < 0:
		_remove_button.text = "ВЫБЕРИТЕ СИМВОЛ В ЛЕНТЕ"
		_remove_button.disabled = true
	else:
		_remove_button.text = "УДАЛИТЬ ВЫБРАННЫЙ  •  %d ЗОЛОТА" % _shop.removal_cost()
		_remove_button.disabled = RunState.gold < _shop.removal_cost() or RunState.ribbon.size() <= int(BalanceData.get_data()["run"]["min_ribbon_size"])

func _buy(index: int) -> void:
	var result := _shop.buy_offer(index)
	_message.text = result["message"]
	_message.add_theme_color_override("font_color", UITheme.GREEN if result["success"] else UITheme.RED)
	_refresh()

func _remove() -> void:
	if not _ribbon_editor_visible:
		return
	var result := _shop.remove_symbol(_editor.selected_index)
	if result["success"]:
		_editor.selected_index = -1
	_message.text = result["message"]
	_message.add_theme_color_override("font_color", UITheme.GREEN if result["success"] else UITheme.RED)
	_editor.refresh()
	_refresh()

func _buy_spell(index: int) -> void:
	var result := _magic.buy_offer(index)
	_message.text = result["message"]
	_message.add_theme_color_override("font_color", UITheme.GREEN if result["success"] else UITheme.RED)
	_refresh()

func _discard_spell(index: int) -> void:
	var result := _magic.discard(index)
	_message.text = result["message"]
	_message.add_theme_color_override("font_color", UITheme.GREEN if result["success"] else UITheme.RED)
	_refresh()

func _refresh_offers() -> void:
	var result := _shop.refresh_offers()
	_message.text = result["message"]
	_refresh()

func _next_wave() -> void:
	RunState.advance_wave()
	GameState.show_run()

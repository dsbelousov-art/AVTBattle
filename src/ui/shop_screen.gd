extends Control

const HudScene := preload("res://scenes/components/hud.tscn")
const ReelEditorScene := preload("res://scenes/components/reel_editor.tscn")

var _shop := ShopSystem.new()
var _editor: PanelContainer
var _offers_row: HBoxContainer
var _remove_button: Button
var _reroll_button: Button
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
	_editor = ReelEditorScene.instantiate()
	_editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_editor.symbol_selected.connect(func(_index: int) -> void: _refresh_remove())
	main.add_child(_editor)
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 510
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 12)
	main.add_child(right)
	var title := UITheme.label("МАСТЕРСКАЯ ЛЕНТЫ", 22, UITheme.GOLD)
	right.add_child(title)
	var subtitle := UITheme.label("Покупайте сильные символы и удаляйте лишние. Чем короче лента, тем выше шанс нужной линии.", 13, UITheme.MUTED)
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(subtitle)
	_offers_row = HBoxContainer.new()
	_offers_row.add_theme_constant_override("separation", 10)
	right.add_child(_offers_row)
	_reroll_button = UITheme.button("ОБНОВИТЬ 3 ПРЕДЛОЖЕНИЯ  •  5 ЗОЛОТА", UITheme.BLUE)
	_reroll_button.pressed.connect(_reroll)
	right.add_child(_reroll_button)
	var divider := HSeparator.new()
	right.add_child(divider)
	right.add_child(UITheme.label("УСЛУГА: УДАЛЕНИЕ СИМВОЛА", 14, UITheme.MUTED))
	_remove_button = UITheme.button("ВЫБЕРИТЕ СИМВОЛ СЛЕВА", UITheme.RED)
	_remove_button.pressed.connect(_remove)
	right.add_child(_remove_button)
	_message = UITheme.label("Покупки необязательны. Золото пригодится для следующей ставки.", 14, UITheme.MUTED)
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_message)
	var next := UITheme.button("К ВОЛНЕ %d  →" % (RunState.wave + 1), UITheme.GREEN)
	next.custom_minimum_size.y = 58
	next.pressed.connect(_next_wave)
	right.add_child(next)

func _refresh() -> void:
	for child in _offers_row.get_children():
		_offers_row.remove_child(child)
		child.queue_free()
	for index in range(_shop.offers.size()):
		var offer: Dictionary = _shop.offers[index]
		var symbol := ReelSymbol.new(offer["symbol"])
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
		buy.disabled = offer["purchased"] or RunState.gold < int(offer["price"]) or RunState.reel.size() >= int(BalanceData.get_data()["run"]["max_reel_size"])
		buy.pressed.connect(_buy.bind(index))
		card.add_child(buy)
	_refresh_remove()
	_reroll_button.text = "ОБНОВИТЬ 3 ПРЕДЛОЖЕНИЯ  •  %d ЗОЛОТА" % int(BalanceData.get_data()["shop"]["reroll"])
	_reroll_button.disabled = RunState.gold < int(BalanceData.get_data()["shop"]["reroll"])

func _refresh_remove() -> void:
	if _editor.selected_index < 0:
		_remove_button.text = "ВЫБЕРИТЕ СИМВОЛ СЛЕВА"
		_remove_button.disabled = true
	else:
		_remove_button.text = "УДАЛИТЬ ВЫБРАННЫЙ  •  %d ЗОЛОТА" % _shop.removal_cost()
		_remove_button.disabled = RunState.gold < _shop.removal_cost() or RunState.reel.size() <= int(BalanceData.get_data()["run"]["min_reel_size"])

func _buy(index: int) -> void:
	var result := _shop.buy_offer(index)
	_message.text = result["message"]
	_message.add_theme_color_override("font_color", UITheme.GREEN if result["success"] else UITheme.RED)
	_refresh()

func _remove() -> void:
	var result := _shop.remove_symbol(_editor.selected_index)
	if result["success"]:
		_editor.selected_index = -1
	_message.text = result["message"]
	_message.add_theme_color_override("font_color", UITheme.GREEN if result["success"] else UITheme.RED)
	_editor.refresh()
	_refresh()

func _reroll() -> void:
	var result := _shop.reroll()
	_message.text = result["message"]
	_refresh()

func _next_wave() -> void:
	RunState.advance_wave()
	GameState.show_run()

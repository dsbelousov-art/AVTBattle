extends Control

const HudScene := preload("res://scenes/components/hud.tscn")

var _inventory := InventorySystem.new()
var _loot := LootSystem.new()
var _summons := SummonSystem.new()
var _selected_uid: int = -1
var _items_list: VBoxContainer
var _roster_list: VBoxContainer
var _details: Label
var _message: Label
var _bonuses: Label
var _report: Label
var _sell_button: Button
var _gray_button: Button
var _continue_button: Button
var _confirm: ConfirmationDialog
var _confirm_action: String = ""

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	RunState.normalize_army()
	_build_ui()
	_refresh()

func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = UITheme.BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 9)
	margin.add_child(page)
	var hud := HudScene.instantiate()
	page.add_child(hud)
	hud.set_status("РЮКЗАК" if RunState.loot_return == "run" else "РАСПРЕДЕЛЕНИЕ ДОБЫЧИ", UITheme.GOLD)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 18)
	page.add_child(header)
	var title := UITheme.label("ТРОФЕИ И ЭКИПИРОВКА", 23, UITheme.GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_bonuses = UITheme.label("", 13, UITheme.MUTED)
	header.add_child(_bonuses)
	_report = UITheme.label("", 12, UITheme.MUTED)
	_report.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(_report)
	var main := HBoxContainer.new()
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 12)
	page.add_child(main)
	var left := UITheme.panel(main)
	left.custom_minimum_size.x = 520
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var left_content := VBoxContainer.new()
	left_content.add_theme_constant_override("separation", 8)
	left.add_child(left_content)
	left_content.add_child(UITheme.label("ДОБЫЧА И БЕСКОНЕЧНЫЙ РЮКЗАК", 15, UITheme.GOLD))
	_details = UITheme.label("", 12, UITheme.MUTED)
	_details.custom_minimum_size.y = 124
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left_content.add_child(_details)
	var item_scroll := ScrollContainer.new()
	item_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	item_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_content.add_child(item_scroll)
	_items_list = VBoxContainer.new()
	_items_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_items_list.add_theme_constant_override("separation", 6)
	item_scroll.add_child(_items_list)
	var right := UITheme.panel(main)
	right.custom_minimum_size.x = 590
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var right_content := VBoxContainer.new()
	right_content.add_theme_constant_override("separation", 8)
	right.add_child(right_content)
	var roster_header := HBoxContainer.new()
	roster_header.add_theme_constant_override("separation", 10)
	right_content.add_child(roster_header)
	var roster_title := UITheme.label("БОЙЦЫ  •  НАЖМИТЕ НА БОЙЦА, ЧТОБЫ НАДЕТЬ ВЫБРАННОЕ", 14, UITheme.GOLD)
	roster_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roster_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	roster_header.add_child(roster_title)
	var auto_button := UITheme.button("АВТОРАСПРЕДЕЛИТЬ", UITheme.BLUE)
	auto_button.custom_minimum_size = Vector2(190, 34)
	auto_button.add_theme_font_size_override("font_size", 11)
	auto_button.tooltip_text = "Надеть лучшие доступные предметы на всех бойцов."
	auto_button.pressed.connect(_auto_equip)
	roster_header.add_child(auto_button)
	var hint := UITheme.label("Можно распределить вручную или нажать «Автораспределить». Сравнивайте характеристики и особые свойства под угрозу следующей волны. Нажатие на надетый предмет снимает его в рюкзак.", 11, UITheme.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right_content.add_child(hint)
	var roster_scroll := ScrollContainer.new()
	roster_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	roster_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_content.add_child(roster_scroll)
	_roster_list = VBoxContainer.new()
	_roster_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_roster_list.add_theme_constant_override("separation", 8)
	roster_scroll.add_child(_roster_list)
	_message = UITheme.label("Выберите предмет, затем совместимого бойца.", 12, UITheme.MUTED)
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(_message)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	page.add_child(buttons)
	_sell_button = UITheme.button("ПРОДАТЬ ВЫБРАННЫЙ", UITheme.GOLD)
	_sell_button.pressed.connect(_sell_selected)
	buttons.add_child(_sell_button)
	_gray_button = UITheme.button("ПРОДАТЬ ВСЕ СЕРЫЕ ВЕЩИ", UITheme.RED)
	_gray_button.pressed.connect(_ask_sell_gray)
	buttons.add_child(_gray_button)
	UITheme.spacer(buttons)
	_continue_button = UITheme.button("ПРОДОЛЖИТЬ", UITheme.GREEN)
	_continue_button.custom_minimum_size.x = 230
	_continue_button.pressed.connect(_continue)
	buttons.add_child(_continue_button)
	_confirm = ConfirmationDialog.new()
	_confirm.title = "Подтверждение продажи"
	_confirm.ok_button_text = "Продать"
	_confirm.cancel_button_text = "Отмена"
	_confirm.confirmed.connect(_confirm_sale)
	add_child(_confirm)

func _refresh() -> void:
	_clear(_items_list)
	_clear(_roster_list)
	if not _inventory.item_by_uid(_selected_uid).is_empty():
		var selected := ItemInstance.new(_inventory.item_by_uid(_selected_uid))
		var class_text := "все классы" if selected.allowed_class().is_empty() else str(BalanceData.ally_data(selected.allowed_class())["name"])
		_details.text = selected.summary() + "\nСлот: %s • Подходит: %s" % [selected.slot_name(), class_text]
		_details.add_theme_color_override("font_color", selected.color())
		_sell_button.disabled = false
		_sell_button.text = "ПРОДАТЬ  •  %d ЗОЛОТА" % selected.sale_price()
	else:
		_selected_uid = -1
		_details.text = "Выберите вещь из списка. Здесь появятся её характеристики, класс и цена продажи."
		_details.add_theme_color_override("font_color", UITheme.MUTED)
		_sell_button.disabled = true
		_sell_button.text = "ПРОДАТЬ ВЫБРАННЫЙ"
	var pending: Array = []
	for uid in RunState.pending_loot:
		var data := _inventory.item_by_uid(int(uid))
		if not data.is_empty():
			pending.append(data)
	if RunState.loot_return == "result":
		_items_list.add_child(UITheme.label("НОВАЯ ДОБЫЧА  •  %d" % pending.size(), 13, UITheme.GOLD))
		if pending.is_empty():
			_items_list.add_child(UITheme.label("С этой волны новых предметов нет.", 12, UITheme.MUTED))
		for data in pending:
			_add_item_button(data)
	var backpack: Array = RunState.backpack.duplicate(true)
	backpack = backpack.filter(func(data: Dictionary) -> bool: return not RunState.pending_loot.has(int(data.get("uid", 0))) or RunState.loot_return != "result")
	backpack.sort_custom(func(first: Dictionary, second: Dictionary) -> bool:
		var first_item := ItemInstance.new(first)
		var second_item := ItemInstance.new(second)
		var first_rank := int(first_item.quality_data().get("rank", 0))
		var second_rank := int(second_item.quality_data().get("rank", 0))
		return first_item.uid > second_item.uid if first_rank == second_rank else first_rank > second_rank
	)
	_items_list.add_child(UITheme.label("РЮКЗАК  •  %d" % backpack.size(), 13, UITheme.BLUE))
	if backpack.is_empty():
		_items_list.add_child(UITheme.label("Рюкзак пуст.", 12, UITheme.MUTED))
	for data in backpack:
		_add_item_button(data)
	_refresh_roster()
	var gray := _inventory.gray_sale()
	_gray_button.text = "ПРОДАТЬ ВСЕ СЕРЫЕ  •  %d  •  +%d" % [int(gray["count"]), int(gray["total"])]
	_gray_button.disabled = int(gray["count"]) == 0
	var current := _loot.army_bonuses_from_roster(RunState.army_roster)
	_bonuses.text = "Лут +%d%%  •  Качество ×%.2f  •  Продажа ×%.2f" % [roundi(float(current["quantity"]) * 100.0), float(current["quality"]), float(current["sale"])]
	if RunState.loot_return == "result":
		var drops: Array = RunState.loot_report.get("drops", [])
		var recovered: Array = RunState.loot_report.get("recovered", [])
		var lost: Array = RunState.loot_report.get("lost", [])
		_report.text = "После боя: выпало %d • возвращено с погибших %d • потеряно %d. Выжившие полностью восстановили здоровье. Экипировка погибших частично теряется; оранжевые реликвии возвращаются всегда." % [drops.size(), recovered.size(), lost.size()]
		var revived := int(RunState.loot_report.get("revived", 0))
		if revived > 0:
			_report.text += " Госпиталь вернул бойцов: %d." % revived
	else:
		_report.text = "Рюкзак и экипировка действуют до конца текущей кампании. После её завершения золото уйдёт в казну, а армия и предметы начнут новую кампанию с чистого листа."
	if RunState.loot_return == "run":
		_continue_button.text = "ВЕРНУТЬСЯ К ПОДГОТОВКЕ"
	elif RunState.finished:
		_continue_button.text = "К ИТОГАМ КАМПАНИИ  →"
	else:
		_continue_button.text = "В МАГАЗИН  →"

func _refresh_roster() -> void:
	var selected := ItemInstance.new(_inventory.item_by_uid(_selected_uid)) if _selected_uid >= 0 else null
	for index in range(RunState.army_roster.size()):
		var descriptor: Dictionary = RunState.army_roster[index]
		var unit: UnitInstance = _summons.create_allies([descriptor])[0]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UITheme.style(UITheme.PANEL_LIGHT, unit.data.color.darkened(0.25)))
		_roster_list.add_child(card)
		var content := VBoxContainer.new()
		content.add_theme_constant_override("separation", 5)
		card.add_child(content)
		var stats := "%s  •  Ур.%d  •  HP %d/%d  •  Урон %.1f  •  Атак/с %.2f" % [unit.data.display_name, unit.level, ceili(unit.hp), roundi(unit.data.max_hp), unit.data.damage, unit.data.attacks_per_second]
		if unit.data.heal_per_second > 0.0:
			stats += "  •  Лечение %.1f" % unit.data.heal_per_second
		if unit.data.armor > 0.0:
			stats += "  •  Броня %d%%" % roundi(unit.data.armor * 100.0)
		var unit_button := UITheme.button(stats, unit.data.color)
		unit_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		unit_button.add_theme_font_size_override("font_size", 12)
		unit_button.custom_minimum_size.y = 40
		unit_button.pressed.connect(_equip_selected.bind(index))
		content.add_child(unit_button)
		if selected != null and selected.compatible_with(unit.data.id):
			var current := ItemInstance.new(_inventory.equipped_item(index, selected.slot()))
			var comparison := _comparison(selected, current)
			var difference := UITheme.label(comparison, 11, UITheme.GREEN if selected.power_score() >= current.power_score() else UITheme.RED)
			difference.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			content.add_child(difference)
		var slots := GridContainer.new()
		slots.columns = 2
		slots.add_theme_constant_override("h_separation", 6)
		slots.add_theme_constant_override("v_separation", 5)
		content.add_child(slots)
		for slot_id in InventorySystem.SLOTS:
			var data := _inventory.equipped_item(index, slot_id)
			var slot_text := "%s: пусто" % ItemInstance.SLOT_NAMES[slot_id]
			var color := UITheme.MUTED
			if not data.is_empty():
				var item := ItemInstance.new(data)
				slot_text = "%s: %s\n%s • нажмите, чтобы снять" % [ItemInstance.SLOT_NAMES[slot_id], item.display_name(), item.quality_name()]
				if not item.special_id().is_empty():
					slot_text += "\nОсобое: %s" % str(item.special_data().get("name", item.special_id()))
				color = item.color()
			var slot_button := UITheme.button(slot_text, color)
			if not data.is_empty():
				slot_button.tooltip_text = ItemInstance.new(data).summary()
			slot_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			slot_button.add_theme_font_size_override("font_size", 11)
			slot_button.custom_minimum_size.y = 62 if not data.is_empty() and not ItemInstance.new(data).special_id().is_empty() else 45
			slot_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			slot_button.pressed.connect(_slot_pressed.bind(index, slot_id))
			slots.add_child(slot_button)
	if RunState.army_roster.is_empty():
		_roster_list.add_child(UITheme.label("Армия уничтожена. Кампания завершена: оставшееся золото уйдёт в казну.", 15, UITheme.RED))

func _add_item_button(data: Dictionary) -> void:
	var item := ItemInstance.new(data)
	var prefix := "▶ " if item.uid == _selected_uid else ""
	var text := "%s%s  •  %s  •  Ур.%d\n%s" % [prefix, item.display_name(), item.quality_name(), item.item_level, "  •  ".join(item.stat_lines())]
	if not item.special_id().is_empty():
		text += "\nОсобое: %s" % str(item.special_data().get("name", item.special_id()))
	var button := UITheme.button(text, item.color())
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 11)
	button.custom_minimum_size.y = 74 if not item.special_id().is_empty() else 58
	button.tooltip_text = item.summary()
	button.pressed.connect(_select_item.bind(item.uid))
	_items_list.add_child(button)

func _comparison(selected: ItemInstance, current: ItemInstance) -> String:
	if current.type_id.is_empty():
		return "Слот свободен: " + "  •  ".join(selected.stat_lines())
	var keys: Dictionary = {}
	for stat_id in selected.stats:
		keys[stat_id] = true
	for stat_id in current.stats:
		keys[stat_id] = true
	var parts: Array = []
	for stat_id in keys:
		var delta := float(selected.stats.get(stat_id, 0.0)) - float(current.stats.get(stat_id, 0.0))
		if is_zero_approx(delta):
			continue
		var definition: Dictionary = BalanceData.get_data()["loot"]["affixes"].get(stat_id, {})
		var title := str(definition.get("name", stat_id))
		parts.append("%s %+.2f" % [title, delta] if str(definition.get("kind", "")) == "coefficient" else "%s %+.1f%%" % [title, delta * 100.0])
	if selected.special_id() != current.special_id():
		if not selected.special_id().is_empty():
			parts.append("Особое: %s" % str(selected.special_data().get("name", selected.special_id())))
		elif not current.special_id().is_empty():
			parts.append("Потеря особого свойства: %s" % str(current.special_data().get("name", current.special_id())))
	return "Сравнение: " + ("  •  ".join(parts) if not parts.is_empty() else "характеристики совпадают")

func _select_item(uid: int) -> void:
	_selected_uid = uid
	_refresh()

func _auto_equip() -> void:
	var equipped := _inventory.auto_equip()
	if equipped > 0:
		_selected_uid = -1
		_set_message("Автораспределение: надето предметов — %d." % equipped, UITheme.GREEN)
	else:
		_set_message("Автораспределение не нашло улучшений: надеты лучшие доступные предметы.", UITheme.MUTED)
	_refresh()

func _equip_selected(unit_index: int) -> void:
	if _selected_uid < 0:
		_set_message("Сначала выберите предмет в рюкзаке.", UITheme.MUTED)
		return
	var result := _inventory.equip(unit_index, _selected_uid)
	if result["success"]:
		_selected_uid = -1
	_set_message(result["message"], UITheme.GREEN if result["success"] else UITheme.RED)
	_refresh()

func _slot_pressed(unit_index: int, slot_id: String) -> void:
	if not _inventory.equipped_item(unit_index, slot_id).is_empty():
		var result := _inventory.unequip(unit_index, slot_id)
		_set_message(result["message"], UITheme.GREEN if result["success"] else UITheme.RED)
		_refresh()
	else:
		_equip_selected(unit_index)

func _sell_selected() -> void:
	var data := _inventory.item_by_uid(_selected_uid)
	if data.is_empty():
		return
	var item := ItemInstance.new(data)
	if item.is_legendary():
		_confirm_action = "selected"
		_confirm.dialog_text = "Оранжевая реликвия — редкая вещь с особым свойством.\nВсё равно продать «%s» за %d золота? Золото попадёт в казну только в конце кампании." % [item.display_name(), item.sale_price()]
		_confirm.popup_centered(Vector2i(620, 210))
	else:
		_sell_confirmed()

func _ask_sell_gray() -> void:
	var sale := _inventory.gray_sale()
	if int(sale["count"]) == 0:
		return
	_confirm_action = "gray"
	_confirm.dialog_text = "Продать %d серых предметов за %d золота?\nНадетые предметы не затрагиваются. Действие нельзя отменить." % [int(sale["count"]), int(sale["total"])]
	_confirm.popup_centered(Vector2i(540, 190))

func _confirm_sale() -> void:
	if _confirm_action == "gray":
		var result := _inventory.sell_all_gray()
		_set_message(result["message"], UITheme.GREEN if result["success"] else UITheme.RED)
	elif _confirm_action == "selected":
		_sell_confirmed()
	_confirm_action = ""
	_refresh()

func _sell_confirmed() -> void:
	var result := _inventory.sell(_selected_uid)
	if result["success"]:
		_selected_uid = -1
	_set_message(result["message"], UITheme.GREEN if result["success"] else UITheme.RED)
	_refresh()

func _continue() -> void:
	if RunState.loot_return == "run":
		GameState.save_progress()
		GameState.show_run()
	elif RunState.finished:
		GameState.finish_campaign()
	else:
		RunState.pending_loot.clear()
		GameState.save_progress()
		GameState.show_shop()

func _set_message(text: String, color: Color) -> void:
	_message.text = text
	_message.add_theme_color_override("font_color", color)

func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()

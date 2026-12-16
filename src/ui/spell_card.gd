class_name SpellCard
extends Button

signal spell_drag_started(index: int)
signal spell_drag_finished(index: int)

const IconScript := preload("res://src/ui/ui_icon.gd")

var hand_index: int = -1
var spell_id: String = ""
var _targeted: bool = false
var _drag_active: bool = false
var _icon: Control
var _name_label: Label
var _action_label: Label

func _ready() -> void:
	custom_minimum_size = Vector2(104, 70)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color"]:
		add_theme_color_override(state, Color.TRANSPARENT)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 7)
	margin.add_theme_constant_override("margin_bottom", 7)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(row)
	_icon = IconScript.new()
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_icon)
	var text_box := VBoxContainer.new()
	text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text_box.add_theme_constant_override("separation", 3)
	text_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text_box)
	_name_label = UITheme.label("", 11, UITheme.TEXT)
	_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name_label.max_lines_visible = 2
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_box.add_child(_name_label)
	_action_label = UITheme.label("", 9, UITheme.MUTED)
	_action_label.clip_text = true
	_action_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_box.add_child(_action_label)
	UITheme.ornament(self)

func setup(entry: Dictionary, index: int, battle_active: bool) -> void:
	hand_index = index
	spell_id = str(entry.get("id", ""))
	_targeted = false
	text = ""
	if spell_id.is_empty():
		text = "%d\nПУСТО" % (index + 1)
		_icon.visible = false
		_name_label.text = "%d  •  ПУСТО" % (index + 1)
		_action_label.text = ""
		disabled = true
		modulate = Color(1, 1, 1, 0.48)
		tooltip_text = "Купите карту в магазине между волнами"
		add_theme_stylebox_override("normal", UITheme.style(UITheme.INSET, UITheme.BORDER.darkened(0.3)))
		return
	var data := MagicSystem.spell_data(spell_id)
	var color := Color(str(data.get("color", "#c8ad79")))
	_targeted = data.get("type", "") == "target"
	var used := bool(entry.get("used", false))
	var action := "АВТО  •  1 ВОЛНА"
	if data.get("type", "") == "instant":
		action = "НАЖМИ  •  СОХРАНЯЕТСЯ"
	elif _targeted:
		action = "ТЯНИ НА ПОЛЕ"
	if used:
		action = "ИСПОЛЬЗОВАНА"
	_icon.visible = true
	_icon.kind = str(data.get("effect", "charge"))
	_icon.ink = color.lightened(0.12)
	_name_label.text = str(data["name"])
	_name_label.add_theme_color_override("font_color", UITheme.TEXT)
	_action_label.text = action
	_action_label.add_theme_color_override("font_color", color.lightened(0.12) if not used else UITheme.MUTED)
	text = "%s\n%s\n%s" % [data["short"], data["name"], action]
	disabled = used or not battle_active or data.get("type", "") == "passive"
	modulate = Color(1, 1, 1, 0.55) if used else Color.WHITE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not disabled else Control.CURSOR_ARROW
	var lifecycle := "Сгорает после этой волны" if data.get("type", "") == "passive" else "Если не применена, переходит на следующую волну"
	if used:
		lifecycle = "Уже использована; слот освободится после волны"
	tooltip_text = "%s\n%s\n%s" % [data["name"], data["description"], lifecycle]
	add_theme_stylebox_override("normal", UITheme.style(UITheme.INSET, color.darkened(0.25)))
	add_theme_stylebox_override("hover", UITheme.style(UITheme.PANEL_LIGHT, color))
	add_theme_stylebox_override("pressed", UITheme.style(color.darkened(0.35), color))
	add_theme_stylebox_override("disabled", UITheme.style(UITheme.PANEL, color.darkened(0.55)))
	add_theme_color_override("font_color", Color.TRANSPARENT)
	add_theme_color_override("font_disabled_color", Color.TRANSPARENT)

func _get_drag_data(_at_position: Vector2) -> Variant:
	if disabled or not _targeted or spell_id.is_empty():
		return null
	var data := MagicSystem.spell_data(spell_id)
	var preview := UITheme.label("%s\nОтпустите над полем" % data["name"], 15, Color(str(data["color"])))
	preview.add_theme_stylebox_override("normal", UITheme.style(UITheme.PANEL_LIGHT, Color(str(data["color"]))))
	set_drag_preview(preview)
	_begin_spell_drag()
	return {"type": "spell", "hand_index": hand_index}

func _begin_spell_drag() -> void:
	_drag_active = true
	spell_drag_started.emit(hand_index)

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and _drag_active:
		_drag_active = false
		spell_drag_finished.emit(hand_index)

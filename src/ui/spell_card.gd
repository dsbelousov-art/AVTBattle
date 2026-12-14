class_name SpellCard
extends Button

signal spell_drag_started(index: int)
signal spell_drag_finished(index: int)

var hand_index: int = -1
var spell_id: String = ""
var _targeted: bool = false
var _drag_active: bool = false

func _ready() -> void:
	custom_minimum_size = Vector2(104, 80)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_font_size_override("font_size", 12)

func setup(entry: Dictionary, index: int, battle_active: bool) -> void:
	hand_index = index
	spell_id = str(entry.get("id", ""))
	_targeted = false
	if spell_id.is_empty():
		text = "%d\nПУСТО" % (index + 1)
		disabled = true
		tooltip_text = "Купите карту в магазине между волнами"
		add_theme_stylebox_override("normal", UITheme.style(UITheme.PANEL, UITheme.BORDER))
		return
	var data := MagicSystem.spell_data(spell_id)
	var color := Color(str(data.get("color", "#f2cc60")))
	_targeted = data.get("type", "") == "target"
	var used := bool(entry.get("used", false))
	var action := "АВТО • 1 ВОЛНА"
	if data.get("type", "") == "instant":
		action = "НАЖМИ • СОХРАНЯЕТСЯ"
	elif _targeted:
		action = "ТЯНИ НА ПОЛЕ"
	if used:
		action = "ИСПОЛЬЗОВАНА"
	text = "%s\n%s\n%s" % [data["short"], data["name"], action]
	disabled = used or not battle_active or data.get("type", "") == "passive"
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not disabled else Control.CURSOR_ARROW
	var lifecycle := "Сгорает после этой волны" if data.get("type", "") == "passive" else "Если не применена, переходит на следующую волну"
	if used:
		lifecycle = "Уже использована; слот освободится после волны"
	tooltip_text = "%s\n%s\n%s" % [data["name"], data["description"], lifecycle]
	add_theme_stylebox_override("normal", UITheme.style(Color("#182039"), color.darkened(0.2), 7))
	add_theme_stylebox_override("hover", UITheme.style(Color("#24304b"), color, 7))
	add_theme_stylebox_override("pressed", UITheme.style(color.darkened(0.35), color, 7))
	add_theme_stylebox_override("disabled", UITheme.style(Color("#141c2f"), color.darkened(0.55), 7))
	add_theme_color_override("font_color", color.lightened(0.25))
	add_theme_color_override("font_disabled_color", color.darkened(0.1))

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

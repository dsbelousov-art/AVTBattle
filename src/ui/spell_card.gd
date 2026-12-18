class_name SpellCard
extends "res://src/ui/strongholds/card.gd"

# Описание для клавиатурной навигации и существующих проверок руки.
func setup(entry: Dictionary, index: int, battle_active: bool, capacity := 5, can_revive := false) -> void:
	super.setup(entry,index,battle_active,capacity,can_revive)
	if spell_id.is_empty():
		text = caption.text
	else:
		var action: String = {"passive":"АВТО", "instant":"НАЖМИ", "target":"ТЯНИ НА ПОЛЕ"}[MagicSystem.spell_data(spell_id).type]
		text = caption.text + " · " + ("ИСПОЛЬЗОВАНА" if entry.get("used",false) else action)
	clip_text = true
	for key in ["font_color","font_hover_color","font_pressed_color","font_disabled_color","font_focus_color","font_hover_pressed_color"]:
		add_theme_color_override(key,Color.TRANSPARENT)

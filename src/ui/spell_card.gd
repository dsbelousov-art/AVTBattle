class_name SpellCard
extends "res://src/ui/strongholds/card.gd"

const Gates := preload("strongholds/gates.gd")
const Tarot = preload("strongholds/tarot.gd")
const Trim = preload("strongholds/battle_trim.gd")
var _divider := Trim.trim("divider")
var _rim := Trim.trim("spell")

func _init() -> void:
	super()
	custom_minimum_size = Vector2(220,177)
	texture_filter = TEXTURE_FILTER_LINEAR
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.custom_minimum_size = Vector2.ZERO
	art.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	# Одна рамка поверх лицевой стороны, рубашки и текста.
	var binding := Panel.new()
	binding.add_theme_stylebox_override("panel",_rim)
	binding.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(binding)
	binding.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for item in [caption,summary]:
		item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		item.add_theme_constant_override("line_spacing",-2)
	for event in [mouse_entered,mouse_exited,focus_entered,focus_exited]:
		event.connect(_update_rim)
	resized.connect(_layout_card)

func _update_rim() -> void:
	var active := has_focus() or is_hovered()
	_rim.modulate_color = Color(1.45,1.3,1.15) if active else Color.WHITE

func _layout_card() -> void:
	var width := clampf(size.x-144,103,124)
	pivot_offset = Vector2(size.x if hand_index == 4 else size.x/2, size.y)
	art.position = Vector2(7,8)
	art.size = Vector2(width-7,size.y-16)
	passive_badge.position = Vector2((width-passive_badge.size.x)/2+4,12)
	var space := size.x-width-19
	caption.position = Vector2(width+7,7)
	summary.position = Vector2(width+7,68)
	_fit_text(caption,Vector2(space,45),21)
	_fit_text(summary,Vector2(space,size.y-80),18)
	queue_redraw()

func _fit_text(label: Label, bounds: Vector2, pixels: int) -> void:
	var font := label.get_theme_font("font")
	var words := label.text.replace("\n"," ").split(" ")
	label.size = bounds
	# Уровень и множитель по возможности остаются на одной строке с названием.
	if label == caption and words.size() > 1 and words[-1].length() <= 3:
		while pixels > 17 and font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x > bounds.x:
			pixels -= 1
	while pixels >= 12:
		label.add_theme_font_size_override("font_size",pixels)
		var fits := true
		for word in words:
			if font.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x > bounds.x:
				fits = false
				break
		if fits and label.get_minimum_size().y <= bounds.y:
			break
		pixels -= 1
	label.size = bounds

func _draw() -> void:
	draw_rect(Rect2(7,8,size.x-14,size.y-16),Gates.PLUM)
	var edge := art.get_rect().end.x
	draw_rect(Rect2(edge,7,3,size.y-14),Color("#704a37"))
	draw_rect(Rect2(edge,7,1.5,size.y-14),Color("#e4bf87"))
	draw_style_box(_divider,Rect2(caption.position.x+5,53,caption.size.x-10,20))

func _get_drag_data(_where: Vector2) -> Variant:
	if disabled or not targeted:
		return null
	var ghost := TextureRect.new()
	ghost.texture = art.texture
	ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ghost.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	ghost.custom_minimum_size = art.size * get_global_transform().get_scale()
	ghost.modulate.a = 0.85
	set_drag_preview(ghost)
	_begin_spell_drag()
	return {"type":"spell","hand_index":hand_index}

# Описание для клавиатурной навигации и существующих проверок руки.
func setup(entry: Dictionary, index: int, battle_active: bool, capacity := 5, can_revive := false) -> void:
	super.setup(entry,index,battle_active,capacity,can_revive)
	art.texture = Tarot.texture(spell_id,index >= capacity)
	summary.add_theme_color_override("font_color",Gates.IVORY)
	if index < capacity:
		summary.text = summary.text.replace("\n"," ")
	_layout_card()
	if spell_id.is_empty():
		text = caption.text
	else:
		var action: String = {"passive":"АВТО", "instant":"НАЖМИ", "target":"ТЯНИ НА ПОЛЕ"}[MagicSystem.spell_data(spell_id).type]
		text = caption.text + " · " + ("ИСПОЛЬЗОВАНА" if entry.get("used",false) else action)
	clip_text = true
	for key in ["font_color","font_hover_color","font_pressed_color","font_disabled_color","font_focus_color","font_hover_pressed_color"]:
		add_theme_color_override(key,Color.TRANSPARENT)

class_name UnitArtButton
extends Button

signal swap_requested(source: Dictionary, target: Dictionary)
signal asset_requested(art_id: String, section: String, unit_id: String)

var art_id: String = "guardian"
var section: String = ""
var unit_id: String = ""
var asset_only: bool = false
var show_label: bool = false
var _image: TextureRect
var _name_label: Label

func _ready() -> void:
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(94, 82)
	tooltip_text = "Перетащите изображение на другого юнита"
	_image = TextureRect.new()
	_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_image.offset_left = 5
	_image.offset_top = 5
	_image.offset_right = -5
	_image.offset_bottom = -24 if show_label else -5
	add_child(_image)
	if show_label:
		_name_label = Label.new()
		_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_name_label.add_theme_font_size_override("font_size", 10)
		_name_label.add_theme_color_override("font_color", UITheme.MUTED)
		_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_name_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		_name_label.offset_top = -23
		_name_label.offset_bottom = -3
		add_child(_name_label)
	_refresh()

func set_art(value: String) -> void:
	art_id = value
	if _image != null:
		_refresh()

func _refresh() -> void:
	var model := _preview_unit()
	_image.texture = UnitAnimation.preview_texture(model) if model != null else UnitArt.portrait(art_id)
	if _name_label != null:
		_name_label.text = str(UnitArt.LABELS.get(art_id, art_id))
	if asset_only:
		tooltip_text = "%s\nПеретащите на портрет юнита" % UnitArt.LABELS.get(art_id, art_id)
	elif model != null:
		tooltip_text = "%s\nБоевой ассет: %s\nПеретащите на другой портрет, чтобы поменять изображения местами" % [UnitArt.LABELS.get(art_id, art_id), UnitAnimation.profile_for(model)]

func _preview_unit() -> UnitInstance:
	if asset_only or unit_id.is_empty() or not BalanceData.get_data().get(section, {}).has(unit_id):
		return null
	var data := UnitData.new(unit_id, "ally" if section == "allies" else "enemy")
	data.texture_id = art_id
	return UnitInstance.new(data, Vector2.ZERO)

func _get_drag_data(_at_position: Vector2) -> Variant:
	var preview := TextureRect.new()
	preview.texture = _image.texture
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview.custom_minimum_size = Vector2(96, 96)
	preview.size = Vector2(96, 96)
	set_drag_preview(preview)
	return {"type": "unit_art", "art_id": art_id, "section": section, "unit_id": unit_id}

func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if asset_only or not data is Dictionary or data.get("type", "") != "unit_art":
		return false
	return str(data.get("unit_id", "")) != unit_id or str(data.get("section", "")) != section

func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if str(data.get("unit_id", "")).is_empty():
		asset_requested.emit(str(data["art_id"]), section, unit_id)
	else:
		swap_requested.emit(data, {"art_id": art_id, "section": section, "unit_id": unit_id})

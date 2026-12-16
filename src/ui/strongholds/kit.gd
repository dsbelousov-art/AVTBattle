extends RefCounted

const Atlas = preload("atlas.gd")
const INK := Color("#38251f")
const TEXT := Color("#f7dfad")
const GOLD := Color("#d1aa72")
const MUTED := Color("#acbfd4")
const NIGHT := Color("#111725")
const GREEN := Color("#90c4a0")
const RED := Color("#e88b70")
const SHEETS := {
	"buttons": preload("res://assets/strongholds/buttons.png"),
	"panels": preload("res://assets/strongholds/panels.png"),
	"spells": preload("res://assets/strongholds/spells.png"),
	"badges": preload("res://assets/strongholds/badges.png"),
	"crest": preload("res://assets/strongholds/crest.png"),
	"icons": preload("res://assets/strongholds/icons.png"),
	"materials": preload("res://assets/strongholds/materials.png"),
	"recruits": preload("res://assets/strongholds/recruits.png")
}

static func texture(sheet: String, key: String) -> AtlasTexture:
	var info: Dictionary = Atlas.SHEETS[sheet]
	var index: int = info.ids.find(key)
	assert(index >= 0, "Нет рисунка %s / %s" % [sheet, key])
	var tile := AtlasTexture.new()
	tile.atlas = SHEETS[sheet]
	tile.region = Rect2i(index % info.columns * info.w, floori(float(index) / info.columns) * info.h, info.w, info.h)
	tile.filter_clip = true
	return tile

static func picture(sheet: String, key: String, zoom := 1) -> TextureRect:
	var node := TextureRect.new()
	node.texture = texture(sheet, key)
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.custom_minimum_size = node.texture.get_size() * zoom
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return node

static func panel(kind := "slate") -> NinePatchRect:
	var node := NinePatchRect.new()
	node.texture = texture("panels", kind)
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for side in range(4):
		node.set_patch_margin(side, 10)
	node.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE
	node.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_TILE
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node

static func font() -> Font:
	var face := SystemFont.new()
	face.font_names = PackedStringArray(["Georgia", "PT Serif", "serif"])
	face.font_weight = 700
	return face

static func label(value: String, pixels := 16, color := TEXT, heading := false) -> Label:
	var node := Label.new()
	node.text = value
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.add_theme_font_size_override("font_size", pixels)
	node.add_theme_color_override("font_color", color)
	if heading:
		node.add_theme_font_override("font", font())
	return node

static func button(caption: String) -> Button:
	var node := Button.new()
	node.text = caption
	node.custom_minimum_size = Vector2(130, 40)
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.add_theme_font_size_override("font_size", 16)
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var states := {"normal":"idle","hover":"hover","pressed":"pressed","hover_pressed":"pressed","disabled":"disabled"}
	for state in states:
		var style := StyleBoxTexture.new()
		style.texture = texture("buttons", states[state])
		for side in range(4):
			style.set_texture_margin(side, 30 if side % 2 == 0 else 12)
		style.set_content_margin_all(0)
		if states[state] == "pressed":
			style.content_margin_top = 4
		node.add_theme_stylebox_override(state, style)
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		node.add_theme_color_override(state, TEXT)
	node.add_theme_color_override("font_disabled_color", MUTED)
	return node

static func meter(value: float, maximum: float, color := GREEN) -> ProgressBar:
	var node := ProgressBar.new()
	node.show_percentage = false
	node.max_value = maximum
	node.value = value
	for key in ["background", "fill"]:
		var style := StyleBoxFlat.new()
		style.bg_color = NIGHT if key == "background" else color
		style.border_color = INK
		style.set_border_width_all(2)
		node.add_theme_stylebox_override(key, style)
	return node

static func separator() -> ColorRect:
	var bar := ColorRect.new()
	bar.color = Color("#68543f")
	bar.custom_minimum_size = Vector2(1,1)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bar

static func tooltip(value: String) -> Control:
	var box := PanelContainer.new()
	var surface := StyleBoxFlat.new()
	surface.bg_color = NIGHT
	surface.border_color = GOLD
	surface.set_border_width_all(1)
	surface.set_content_margin_all(12)
	box.add_theme_stylebox_override("panel", surface)
	var text := label(value)
	text.custom_minimum_size.x = 320
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(text)
	return box

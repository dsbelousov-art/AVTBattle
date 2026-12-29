extends RefCounted

const SHEET := preload("res://assets/strongholds/battle_trim.png")
const PARTS := {
	"exit": Rect2(319, 1, 65, 47),
	"settings": Rect2(386, 1, 65, 47),
	"sound": Rect2(453, 1, 66, 47),
	"guardian": Rect2(521, 1, 84, 100),
	"archer": Rect2(607, 1, 84, 100),
	"healer": Rect2(693, 1, 82, 100),
	"gold": Rect2(777, 1, 84, 100),
	"charge": Rect2(863, 1, 84, 100),
	"lever": Rect2(949, 1, 39, 170),
	"redraw": Rect2(1, 176, 78, 53),
	"fight": Rect2(81, 176, 267, 69),
	"spent": Rect2(350, 176, 49, 49),
	"lit": Rect2(401, 176, 48, 49),
	"lock": Rect2(451, 176, 48, 49),
	"back": Rect2(501, 176, 125, 171),
	"heal": Rect2(628, 176, 125, 171),
	"meteor": Rect2(755, 176, 125, 171),
	"wall": Rect2(882, 176, 131, 171),
	"bag": Rect2(1, 349, 31, 30),
	"rune0": Rect2(101, 349, 87, 91),
	"rune1": Rect2(190, 349, 87, 91),
	"rune2": Rect2(279, 349, 87, 91),
	"coins": Rect2(368, 349, 103, 88),
	"closed": Rect2(473, 349, 118, 102),
	"open": Rect2(593, 349, 126, 112),
}
const IVORY := Color("#fbe6c5")
const PLUM := Color("#2c1c2a")
const BRASS := Color("#bc9069")

static func texture(key: String) -> AtlasTexture:
	var tile := AtlasTexture.new()
	tile.atlas = SHEET
	tile.region = PARTS[key]
	tile.filter_clip = true
	return tile

static func picture(parent: Node, key: String, extent: Vector2) -> TextureRect:
	var image := TextureRect.new()
	image.texture = texture(key)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = extent
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	return image

static func frame(fill := PLUM, edge := BRASS, padding := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(2)
	style.set_corner_radius_all(7)
	style.shadow_color = Color("#120b19aa")
	style.shadow_size = 3
	style.set_content_margin_all(padding)
	return style

static func button(parent: Node, key: String, hint: String, callback: Callable) -> Button:
	var btn := Button.new()
	btn.tooltip_text = hint
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.pressed.connect(callback)
	for state in ["normal","hover","pressed","disabled","focus","hover_pressed"]:
		var style := StyleBoxTexture.new()
		style.texture = texture(key)
		if state in ["hover","focus","hover_pressed"]:
			style.modulate_color = Color(1.3,1.22,1.12)
		elif state == "disabled":
			style.modulate_color = Color(0.52,0.48,0.54)
		elif state == "pressed":
			style.modulate_color = Color(0.8,0.74,0.74)
		btn.add_theme_stylebox_override(state,style)
	parent.add_child(btn)
	return btn

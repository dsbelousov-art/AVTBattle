extends RefCounted

# Полосы из tools/strongholds/battle_trim.gd. При растяжении сохраняем размер накладок.
const SHEET := preload("res://assets/strongholds/battle_trim.png")
const PARTS := {
	"phase": [Rect2(1,1,160,46), 30, 0],
	"current": [Rect2(164,1,143,46), 44, 0],
	"joint": [Rect2(280,104,24,46), 0, 0],
	"button": [Rect2(1,51,110,45), 17, 15],
	"divider": [Rect2(115,51,110,20), 0, 0],
	"chain": [Rect2(230,51,17,51), 0, 0],
	"rail": [Rect2(1,106,239,13), 10, 0],
	"studs": [Rect2(249,51,65,40), 32, 0],
	"landscape": [Rect2(320,470,139,161), 69, 69],
	"spell": [Rect2(464,470,54,177), 24, 24],
	"cabinet": [Rect2(1,470,316,292), 32, 204, 64],
}

static func trim(key: String) -> StyleBoxTexture:
	var part: Array = PARTS[key]
	var box := StyleBoxTexture.new()
	box.texture = SHEET
	box.region_rect = part[0]
	for side in 4:
		box.set_texture_margin(side, part[1+side%2])
	if part.size() == 4:
		box.texture_margin_bottom = part[3]
	box.set_content_margin_all(0)
	return box

static func action(btn: Button) -> void:
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for state in ["normal","disabled","focus","pressed","hover","hover_pressed"]:
		var box := trim("button")
		if state in ["hover","focus","hover_pressed"]:
			box.modulate_color = Color(1.35,1.25,1.12)
		elif state in ["pressed","disabled"]:
			box.modulate_color = Color(0.82,0.78,0.8)
		btn.add_theme_stylebox_override(state,box)

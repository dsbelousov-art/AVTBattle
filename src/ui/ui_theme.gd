class_name UITheme
extends RefCounted

const BG := Color("#0b1020")
const PANEL := Color("#141c2f")
const PANEL_LIGHT := Color("#1c2740")
const BORDER := Color("#2b3a55")
const TEXT := Color("#edf2f7")
const MUTED := Color("#93a4bd")
const GOLD := Color("#f2cc60")
const GREEN := Color("#73d99f")
const RED := Color("#ef6a6a")
const BLUE := Color("#58a6ff")

static func style(background: Color, border: Color = BORDER, radius: int = 10) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = background
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(radius)
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.content_margin_top = 10
	box.content_margin_bottom = 10
	return box

static func label(text: String, font_size: int = 16, color: Color = TEXT) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return node

static func button(text: String, accent: Color = GOLD) -> Button:
	var node := Button.new()
	node.text = text
	node.custom_minimum_size.y = 46
	node.add_theme_font_size_override("font_size", 16)
	node.add_theme_color_override("font_color", TEXT)
	node.add_theme_color_override("font_hover_color", Color.WHITE)
	node.add_theme_color_override("font_pressed_color", BG)
	node.add_theme_color_override("font_disabled_color", MUTED.darkened(0.35))
	node.add_theme_stylebox_override("normal", style(PANEL_LIGHT, accent.darkened(0.25)))
	node.add_theme_stylebox_override("hover", style(PANEL_LIGHT.lightened(0.1), accent))
	node.add_theme_stylebox_override("pressed", style(accent, accent))
	node.add_theme_stylebox_override("disabled", style(PANEL.darkened(0.15), BORDER.darkened(0.2)))
	node.add_theme_stylebox_override("focus", style(Color.TRANSPARENT, accent))
	return node

static func panel(parent: Node, background: Color = PANEL) -> PanelContainer:
	var node := PanelContainer.new()
	node.add_theme_stylebox_override("panel", style(background))
	parent.add_child(node)
	return node

static func spacer(parent: Node, expand: bool = true) -> Control:
	var node := Control.new()
	if expand:
		node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(node)
	return node

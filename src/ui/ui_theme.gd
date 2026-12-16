class_name UITheme
extends RefCounted

const OrnamentScript := preload("res://src/ui/ui_ornament.gd")

const BG := Color("#0f0c11")
const PANEL := Color("#201b20")
const PANEL_LIGHT := Color("#30252a")
const INSET := Color("#141116")
const BORDER := Color("#6d5953")
const TEXT := Color("#e8dfcc")
const MUTED := Color("#a79d90")
const GOLD := Color("#c8ad79")
const SELECTION := Color("#b85f58")
const GREEN := Color("#92b58c")
const RED := Color("#d27067")
const BLUE := Color("#75a9a4")

static var _display_font: Font

static func display_font() -> Font:
	if _display_font == null:
		var font := SystemFont.new()
		font.font_names = PackedStringArray(["PT Serif Caption", "Georgia", "Times New Roman", "serif"])
		_display_font = font
	return _display_font

static func style(background: Color, border: Color = BORDER, radius: int = 0) -> StyleBoxFlat:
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

static func heading(text: String, font_size: int = 23, color: Color = GOLD) -> Label:
	var node := label(text, font_size, color)
	node.add_theme_font_override("font", display_font())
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

static func primary_button(text: String) -> Button:
	var node := button(text, GOLD)
	node.add_theme_color_override("font_color", INSET)
	node.add_theme_color_override("font_hover_color", INSET)
	node.add_theme_color_override("font_pressed_color", TEXT)
	node.add_theme_stylebox_override("normal", style(GOLD, GOLD))
	node.add_theme_stylebox_override("hover", style(GOLD.lightened(0.12), GOLD.lightened(0.12)))
	node.add_theme_stylebox_override("pressed", style(GOLD.darkened(0.18), GOLD))
	return node

static func select_button(node: Button, selected: bool, accent: Color = SELECTION) -> void:
	if selected:
		node.add_theme_stylebox_override("normal", style(Color(accent, 0.16), accent))
		node.add_theme_stylebox_override("hover", style(Color(accent, 0.26), accent.lightened(0.12)))
		node.add_theme_stylebox_override("pressed", style(accent, accent))
	else:
		node.add_theme_stylebox_override("normal", style(INSET, BORDER.darkened(0.15)))
		node.add_theme_stylebox_override("hover", style(PANEL_LIGHT, accent))

static func panel(parent: Node, background: Color = PANEL) -> PanelContainer:
	var node := PanelContainer.new()
	node.add_theme_stylebox_override("panel", style(background))
	parent.add_child(node)
	ornament(node)
	return node

static func ornament(parent: Control, accent: Color = SELECTION) -> Control:
	var node := OrnamentScript.new()
	node.accent = accent
	parent.add_child(node)
	return node

static func spacer(parent: Node, expand: bool = true) -> Control:
	var node := Control.new()
	if expand:
		node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(node)
	return node

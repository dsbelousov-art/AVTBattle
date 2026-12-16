extends RefCounted

const Kit = preload("kit.gd")

static func border(kind := "slate", padding := 14) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = Kit.texture("panels", kind)
	for side in range(4):
		box.set_texture_margin(side,10)
	box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.set_content_margin_all(padding)
	return box

static func stack(parent: Node, gap := 8) -> VBoxContainer:
	var node := VBoxContainer.new()
	node.add_theme_constant_override("separation",gap)
	parent.add_child(node)
	return node

static func row(parent: Node, gap := 8) -> HBoxContainer:
	var node := HBoxContainer.new()
	node.add_theme_constant_override("separation",gap)
	parent.add_child(node)
	return node

static func text(parent: Node, value: String, pixels := 16, color := Kit.TEXT, heading := false) -> Label:
	var label := Kit.label(value,pixels,color,heading)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

static func panel(parent: Node, kind := "slate", padding := 14) -> PanelContainer:
	var node := PanelContainer.new()
	node.add_theme_stylebox_override("panel",border(kind,padding))
	parent.add_child(node)
	return node

static func action(parent: Node, caption: String, callback: Callable) -> Button:
	var btn := Kit.button(caption)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.pressed.connect(callback)
	parent.add_child(btn)
	return btn

static func option(parent: Node, callback: Callable) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size.y = 68
	btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for key in ["normal","disabled","focus","pressed","hover"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Kit.NIGHT
		box.border_color = Color("#394b68")
		if key in ["focus","pressed","hover"]:
			box.bg_color = Color("#202d45")
			box.border_color = Kit.GOLD
		box.set_border_width_all(2)
		btn.add_theme_stylebox_override(key,box)
	btn.pressed.connect(callback)
	parent.add_child(btn)
	return btn

static func interior(btn: Button) -> HBoxContainer:
	var inner := row(btn,12)
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner.offset_left = 10
	inner.offset_right = -12
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return inner

static func column(parent: Node, expand := false) -> VBoxContainer:
	var col := stack(parent,2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	if expand:
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return col

# Расширяем только склоны по обе стороны от солнца. Башни и солнце сохраняют пропорции.
class Valley extends Control:
	const SKY := preload("res://assets/strongholds/valley.png")

	func _draw() -> void:
		var zoom := minf(size.x / SKY.get_width(),size.y / 104.0)
		var height := minf(SKY.get_height(),size.y / zoom)
		var edges := [0,160,260,310,500]
		var sun := roundf(size.x * 0.57)
		var cuts := [0,roundf(160*zoom),sun-roundf(25*zoom),sun+roundf(25*zoom),size.x]
		for i in range(4):
			var source := Rect2(edges[i],0,edges[i+1]-edges[i],height)
			var target := Rect2(cuts[i],0,cuts[i+1]-cuts[i],size.y)
			draw_texture_rect_region(SKY,target,source)

class_name UIOrnament
extends Control

var accent := Color("#b85f58")
var line_color := Color("#c8ad79")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)

func _draw() -> void:
	if size.x < 24.0 or size.y < 24.0:
		return
	var rect := Rect2(Vector2(2, 2), size - Vector2(4, 4))
	draw_rect(rect, Color(line_color, 0.13), false, 1.0)
	var length := minf(12.0, minf(size.x, size.y) * 0.16)
	var ink := Color(line_color, 0.68)
	var corners := [
		Vector2(4, 4), Vector2(size.x - 4, 4),
		Vector2(4, size.y - 4), size - Vector2(4, 4)
	]
	for corner in corners:
		var sx := 1.0 if corner.x < size.x * 0.5 else -1.0
		var sy := 1.0 if corner.y < size.y * 0.5 else -1.0
		draw_line(corner, corner + Vector2(sx * length, 0), ink, 1.0)
		draw_line(corner, corner + Vector2(0, sy * length), ink, 1.0)
	var top := Vector2(size.x * 0.5, 0)
	draw_colored_polygon(PackedVector2Array([
		top + Vector2(-4, 0), top + Vector2(0, -3),
		top + Vector2(4, 0), top + Vector2(0, 3)
	]), accent)

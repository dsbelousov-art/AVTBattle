class_name UIIcon
extends Control

var kind := "coin":
	set(value):
		kind = value
		queue_redraw()
var ink := UITheme.GOLD:
	set(value):
		ink = value
		queue_redraw()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(30, 30)
	resized.connect(queue_redraw)

func _draw() -> void:
	var center := size * 0.5
	var factor := minf(size.x, size.y) / 38.0
	match kind:
		"coin":
			draw_circle(center, 15 * factor, ink)
			draw_circle(center, 11 * factor, UITheme.INSET)
			draw_arc(center, 8 * factor, -1.1, 1.1, 16, ink, 2 * factor, true)
			draw_line(center + Vector2(-2, -8) * factor, center + Vector2(-2, 8) * factor, ink, 2 * factor, true)
		"guardian":
			var helmet := PackedVector2Array([Vector2(-14, 12), Vector2(-13, -4), Vector2(-8, -14), Vector2(0, -17), Vector2(8, -14), Vector2(13, -4), Vector2(14, 12), Vector2(7, 16), Vector2(-7, 16)])
			for index in range(helmet.size()):
				helmet[index] = center + helmet[index] * factor
			draw_colored_polygon(helmet, ink)
			draw_rect(Rect2(center + Vector2(-11, -5) * factor, Vector2(22, 5) * factor), UITheme.INSET)
			draw_line(center + Vector2(0, -15) * factor, center + Vector2(0, 13) * factor, UITheme.INSET, 2 * factor, true)
			draw_line(center + Vector2(-6, -18) * factor, center + Vector2(5, -18) * factor, ink, 4 * factor, true)
		"archer":
			draw_arc(center, 16 * factor, -PI * 0.52, PI * 0.52, 24, ink, 3 * factor, true)
			draw_line(center + Vector2(0, -17) * factor, center + Vector2(0, 17) * factor, ink, 1.5 * factor, true)
			draw_line(center + Vector2(-14, 0) * factor, center + Vector2(17, 0) * factor, ink, 2 * factor, true)
			draw_line(center + Vector2(17, 0) * factor, center + Vector2(11, -5) * factor, ink, 2 * factor, true)
		"lancer":
			draw_line(center + Vector2(-12, 15) * factor, center + Vector2(10, -13) * factor, ink, 4 * factor, true)
			var tip := PackedVector2Array([Vector2(8, -17), Vector2(15, -12), Vector2(11, -6)])
			for index in range(tip.size()):
				tip[index] = center + tip[index] * factor
			draw_colored_polygon(tip, ink)
			draw_line(center + Vector2(-13, 2) * factor, center + Vector2(1, 13) * factor, ink, 3 * factor, true)
		"charge", "critical", "attack_speed":
			var points := PackedVector2Array([Vector2(3, -17), Vector2(-10, 2), Vector2(-1, 2), Vector2(-5, 17), Vector2(12, -5), Vector2(3, -5)])
			for index in range(points.size()):
				points[index] = center + points[index] * factor
			draw_colored_polygon(points, ink)
		"heal", "healer", "heal_area", "regeneration":
			draw_rect(Rect2(center + Vector2(-5, -16) * factor, Vector2(10, 32) * factor), ink)
			draw_rect(Rect2(center + Vector2(-16, -5) * factor, Vector2(32, 10) * factor), ink)
		"meteor", "burst", "fire_wall":
			draw_circle(center + Vector2(5, 5) * factor, 8 * factor, ink)
			for offset in [-9, 0, 9]:
				draw_line(center + Vector2(-15 + offset, -16) * factor, center + Vector2(-3 + offset, -4) * factor, ink, 3 * factor, true)
		"wall", "armor":
			for row in range(3):
				for column in range(3):
					var x := -16 + column * 12 + (6 if row % 2 == 1 else 0)
					draw_rect(Rect2(center + Vector2(x, -15 + row * 11) * factor, Vector2(10, 8) * factor), ink, false, 2 * factor)
		"dome", "freeze_all", "ice":
			draw_arc(center + Vector2(0, 6) * factor, 17 * factor, PI, TAU, 24, ink, 3 * factor, true)
			draw_line(center + Vector2(-18, 6) * factor, center + Vector2(18, 6) * factor, ink, 3 * factor, true)
		"bag", "loot":
			draw_rect(Rect2(center + Vector2(-14, -8) * factor, Vector2(28, 24) * factor), ink, false, 3 * factor)
			draw_arc(center + Vector2(0, -8) * factor, 8 * factor, PI, TAU, 16, ink, 3 * factor, true)
		_:
			draw_line(center + Vector2(-10, 12) * factor, center + Vector2(11, -14) * factor, ink, 5 * factor, true)
			draw_line(center + Vector2(-13, 3) * factor, center + Vector2(1, 15) * factor, ink, 3 * factor, true)
			draw_line(center + Vector2(-12, 14) * factor, center + Vector2(-6, 19) * factor, ink, 4 * factor, true)

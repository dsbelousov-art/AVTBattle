extends SceneTree

const UnitArtAssets := preload("res://src/ui/unit_art.gd")

const WIDTH := 1360
const HEIGHT := 1080
const OUTPUT := "res://assets/ui_concepts"

const DIRECTIONS := [
	{
		"slug": "01_brass",
		"name": "01  /  ЛАТУННЫЙ АВТОМАТ",
		"style": "brass",
		"bg": "#080e18", "panel": "#111c2b", "raised": "#19283a", "inset": "#0b1421",
		"border": "#4c5360", "text": "#f0eadc", "muted": "#9da8b4", "accent": "#d6b563",
		"accent_dark": "#6e542a", "selection": "#d6b563", "ally": "#73b9c5", "enemy": "#df756b", "success": "#83c99a",
		"radius": 5, "display_font": "/System/Library/Fonts/Supplemental/Georgia Bold.ttf",
		"body_font": "/System/Library/Fonts/Supplemental/PTSans.ttc"
	},
	{
		"slug": "02_felt",
		"name": "02  /  ЗЕЛЁНЫЙ ЗАЛ",
		"style": "felt",
		"bg": "#071714", "panel": "#102923", "raised": "#193a31", "inset": "#091d19",
		"border": "#715b3d", "text": "#f3eddc", "muted": "#a7b5a8", "accent": "#e2c47d",
		"accent_dark": "#765b32", "selection": "#e2c47d", "ally": "#6fc3b3", "enemy": "#e18270", "success": "#91cf9c",
		"radius": 12, "display_font": "/System/Library/Fonts/Supplemental/Palatino.ttc",
		"body_font": "/System/Library/Fonts/Supplemental/Arial.ttf"
	},
	{
		"slug": "03_gothic",
		"name": "03  /  ПЕПЕЛ И КОСТЬ",
		"style": "gothic",
		"bg": "#0f0c11", "panel": "#201b20", "raised": "#30252a", "inset": "#141116",
		"border": "#6d5953", "text": "#e8dfcc", "muted": "#a79d90", "accent": "#c8ad79",
		"accent_dark": "#69543b", "selection": "#b85f58", "ally": "#75a9a4", "enemy": "#d27067", "success": "#92b58c",
		"radius": 0, "display_font": "/System/Library/Fonts/Supplemental/Times New Roman Bold.ttf",
		"body_font": "/System/Library/Fonts/Supplemental/PTSerifCaption.ttf"
	}
]

class ConceptCanvas:
	extends Control

	var p: Dictionary
	var body: Font
	var display: Font
	var sprites: Dictionary = {}

	func setup(direction: Dictionary) -> void:
		p = direction
		size = Vector2(WIDTH, HEIGHT)
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		body = _font(str(p["body_font"]))
		display = _font(str(p["display_font"]))
		for id in ["guardian", "archer", "healer", "bruiser", "enemy_archer", "runner"]:
			sprites[id] = UnitArtAssets.portrait(id)

	func _font(path: String) -> Font:
		if ResourceLoader.exists(path):
			return load(path)
		return ThemeDB.fallback_font

	func color(key: String) -> Color:
		return Color(str(p[key]))

	func _style(fill: Color, border: Color, radius: int = -1, width: int = 1) -> StyleBoxFlat:
		var box := StyleBoxFlat.new()
		box.bg_color = fill
		box.border_color = border
		box.set_border_width_all(width)
		box.set_corner_radius_all(int(p["radius"]) if radius < 0 else radius)
		return box

	func panel(rect: Rect2, fill: Color = Color.TRANSPARENT, border: Color = Color.TRANSPARENT, ornament: bool = false) -> void:
		var border_width := 3 if str(p["style"]) == "felt" else 1
		draw_style_box(_style(color("panel") if fill.a == 0 else fill, color("border") if border.a == 0 else border, -1, border_width), rect)
		if str(p["style"]) == "felt":
			draw_style_box(_style(Color.TRANSPARENT, Color(color("accent"), 0.16), int(p["radius"]), 1), rect.grow(-6))
		elif str(p["style"]) == "gothic":
			draw_rect(Rect2(rect.position + Vector2(4, 4), rect.size - Vector2(8, 8)), Color(color("accent"), 0.13), false, 1)
			var top := rect.position + Vector2(rect.size.x * 0.5, 0)
			draw_colored_polygon(PackedVector2Array([top + Vector2(-5, 0), top + Vector2(0, -4), top + Vector2(5, 0), top + Vector2(0, 4)]), color("selection"))
		if ornament:
			_corners(rect)

	func _corners(rect: Rect2) -> void:
		var c := Color(color("accent"), 0.72)
		var length := 14.0
		for corner in [rect.position, Vector2(rect.end.x, rect.position.y), Vector2(rect.position.x, rect.end.y), rect.end]:
			var sx := 1.0 if corner.x == rect.position.x else -1.0
			var sy := 1.0 if corner.y == rect.position.y else -1.0
			draw_line(corner + Vector2(sx * 5, sy * 5), corner + Vector2(sx * length, sy * 5), c, 2)
			draw_line(corner + Vector2(sx * 5, sy * 5), corner + Vector2(sx * 5, sy * length), c, 2)

	func text(value: String, at: Vector2, font_size: int, ink: Color = Color.TRANSPARENT, font: Font = null, width: float = -1, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
		var selected := body if font == null else font
		draw_string(selected, at, value, align, width, font_size, color("text") if ink.a == 0 else ink)

	func centered(value: String, rect: Rect2, font_size: int, ink: Color = Color.TRANSPARENT, font: Font = null) -> void:
		var selected := body if font == null else font
		var measured := selected.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		text(value, Vector2(rect.position.x + (rect.size.x - measured.x) * 0.5, rect.position.y + (rect.size.y + font_size * 0.72) * 0.5), font_size, ink, selected)

	func wrapped(value: String, at: Vector2, max_width: float, font_size: int, ink: Color, line_height: int = 18) -> void:
		var line := ""
		var y := at.y
		for word in value.split(" "):
			var candidate := word if line.is_empty() else line + " " + word
			if body.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > max_width and not line.is_empty():
				text(line, Vector2(at.x, y), font_size, ink)
				y += line_height
				line = word
			else:
				line = candidate
		if not line.is_empty():
			text(line, Vector2(at.x, y), font_size, ink)

	func button(rect: Rect2, label: String, primary: bool = false, selected: bool = false, enabled: bool = true) -> void:
		var fill := color("raised")
		var border := color("border")
		var ink := color("text")
		if primary:
			fill = color("accent") if enabled else color("accent_dark")
			border = color("accent")
			ink = color("inset")
		elif selected:
			fill = Color(color("selection"), 0.20)
			border = color("selection")
		elif not enabled:
			ink = Color(color("muted"), 0.45)
			border = Color(color("border"), 0.45)
		panel(rect, fill, border, selected or primary)
		centered(label, rect, 16, ink)

	func icon(kind: String, center: Vector2, ink: Color, scale_factor: float = 1.0) -> void:
		var s := scale_factor
		match kind:
			"coin":
				draw_circle(center, 15 * s, ink)
				draw_circle(center, 11 * s, color("inset"))
				draw_arc(center, 8 * s, -1.1, 1.1, 16, ink, 2 * s, true)
				draw_line(center + Vector2(-2, -8) * s, center + Vector2(-2, 8) * s, ink, 2 * s, true)
			"charge":
				var points := PackedVector2Array([Vector2(3, -17), Vector2(-10, 2), Vector2(-1, 2), Vector2(-5, 17), Vector2(12, -5), Vector2(3, -5)])
				for i in range(points.size()):
					points[i] = center + points[i] * s
				draw_colored_polygon(points, ink)
			"heal":
				draw_rect(Rect2(center + Vector2(-5, -16) * s, Vector2(10, 32) * s), ink)
				draw_rect(Rect2(center + Vector2(-16, -5) * s, Vector2(32, 10) * s), ink)
			"bow":
				draw_arc(center, 16 * s, -PI * 0.52, PI * 0.52, 24, ink, 3 * s, true)
				draw_line(center + Vector2(0, -17) * s, center + Vector2(0, 17) * s, ink, 1.5 * s, true)
				draw_line(center + Vector2(-13, 0) * s, center + Vector2(17, 0) * s, ink, 2 * s, true)
				draw_line(center + Vector2(17, 0) * s, center + Vector2(11, -5) * s, ink, 2 * s, true)
			"sword":
				draw_line(center + Vector2(-10, 12) * s, center + Vector2(11, -14) * s, ink, 5 * s, true)
				draw_line(center + Vector2(-13, 3) * s, center + Vector2(1, 15) * s, ink, 3 * s, true)
				draw_line(center + Vector2(-12, 14) * s, center + Vector2(-6, 19) * s, ink, 4 * s, true)
			"meteor":
				draw_circle(center + Vector2(5, 5) * s, 8 * s, ink)
				for offset in [-9, 0, 9]:
					draw_line(center + Vector2(-15 + offset, -16) * s, center + Vector2(-3 + offset, -4) * s, ink, 3 * s, true)
			"wall":
				for row in range(3):
					for col in range(3):
						var x := -16 + col * 12 + (6 if row % 2 == 1 else 0)
						draw_rect(Rect2(center + Vector2(x, -15 + row * 11) * s, Vector2(10, 8) * s), ink, false, 2 * s)
			"dome":
				draw_arc(center + Vector2(0, 6) * s, 17 * s, PI, TAU, 24, ink, 3 * s, true)
				draw_line(center + Vector2(-18, 6) * s, center + Vector2(18, 6) * s, ink, 3 * s, true)
			"bag":
				draw_rect(Rect2(center + Vector2(-14, -8) * s, Vector2(28, 24) * s), ink, false, 3 * s)
				draw_arc(center + Vector2(0, -8) * s, 8 * s, PI, TAU, 16, ink, 3 * s, true)

	func _background() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), color("bg"))
		if str(p["style"]) == "felt":
			for y in range(0, HEIGHT, 12):
				for x in range((y / 12) % 2 * 6, WIDTH, 12):
					draw_circle(Vector2(x, y), 0.7, Color(color("ally"), 0.055))
		elif str(p["style"]) == "gothic":
			for x in range(0, WIDTH, 64):
				draw_line(Vector2(x, 0), Vector2(x, HEIGHT), Color(color("accent"), 0.025), 1)

	func _header() -> void:
		panel(Rect2(18, 14, 1324, 72), color("panel"), color("border"), true)
		icon("coin", Vector2(49, 49), color("accent"), 0.9)
		text("ВЛАСТЕЛИН ХАОСА", Vector2(78, 48), 25, color("accent"), display)
		text(str(p["name"]), Vector2(79, 70), 11, color("muted"))
		text("КАМПАНИЯ", Vector2(540, 40), 11, color("muted"))
		text("ВОЛНА 5 / 15", Vector2(540, 65), 20, color("text"), display)
		text("БОСС", Vector2(705, 59), 12, color("enemy"))
		text("ЗОЛОТО", Vector2(1030, 40), 11, color("muted"))
		icon("coin", Vector2(1042, 60), color("accent"), 0.55)
		text("184", Vector2(1062, 67), 23, color("accent"), display)
		button(Rect2(1212, 31, 106, 38), "ЗВУК  ВКЛ")

	func _phases() -> void:
		var labels := ["ВЫЗОВ", "ПРИЗЫВ АРМИИ", "АВТОБОЙ", "РЕЗУЛЬТАТ"]
		var start := 28.0
		var step := 320.0
		for i in range(4):
			var x := start + i * step
			var active := i == 1
			var complete := i == 0
			var ink := color("accent") if active else (color("success") if complete else color("muted"))
			draw_circle(Vector2(x + 8, 111), 8, ink if active or complete else color("raised"))
			text(str(i + 1), Vector2(x + 4, 116), 11, color("inset") if active or complete else ink)
			text(labels[i], Vector2(x + 26, 117), 13, ink)
			if i < 3:
				draw_line(Vector2(x + 164, 111), Vector2(x + step - 18, 111), Color(ink, 0.35), 1)

	func _symbol(cell: Rect2, kind: String, label: String, highlighted: bool) -> void:
		var border := color("selection") if highlighted else Color(color("border"), 0.8)
		var fill := Color(color("selection"), 0.14) if highlighted else color("inset")
		panel(cell, fill, border, highlighted)
		if sprites.has(kind):
			draw_texture_rect(sprites[kind], Rect2(cell.position + Vector2(23, 8), Vector2(58, 58)), false)
		else:
			icon("coin" if kind == "gold" else "charge", cell.position + Vector2(52, 38), color("accent") if kind == "gold" else color("ally"), 1.25)
		centered(label, Rect2(cell.position + Vector2(2, 72), Vector2(cell.size.x - 4, 26)), 13, color("accent") if highlighted else color("muted"))

	func _ribbon() -> void:
		panel(Rect2(18, 144, 386, 896), color("panel"), color("border"), true)
		text("КОНСТРУКТОР ЛЕНТЫ", Vector2(38, 177), 18, color("accent"), display)
		text("ПРИЗЫВЫ  2 / 3", Vector2(282, 176), 12, color("muted"))
		draw_line(Vector2(38, 191), Vector2(384, 191), Color(color("accent"), 0.35), 1)
		var kinds := ["guardian", "archer", "guardian", "healer", "guardian", "gold", "archer", "charge", "guardian"]
		var names := ["Рыцарь", "Стрелок", "Рыцарь", "Жрец", "Рыцарь", "Золото", "Стрелок", "Доблесть", "Рыцарь"]
		for i in range(9):
			var col := i % 3
			var row := i / 3
			_symbol(Rect2(38 + col * 116, 208 + row * 116, 106, 106), kinds[i], names[i], i in [0, 4, 8])
		text("ЛИНИЯ 5  •  РЫЦАРЬ  •  +1 БОЕЦ", Vector2(45, 570), 13, color("accent"))
		for i in range(3):
			button(Rect2(38 + i * 116, 590, 106, 40), "↻  %d" % (i + 1), false, i == 2)
		text("ПЕРЕБРОС ОДНОЙ КОЛОНКИ", Vector2(73, 651), 11, color("muted"))
		button(Rect2(38, 672, 346, 62), "ПРИЗВАТЬ  •  10 ЗОЛОТА", true)
		button(Rect2(38, 746, 346, 48), "В БОЙ ДОСРОЧНО")
		centered("8 ЛИНИЙ  •  3 ГОРИЗОНТАЛИ  •  3 ВЕРТИКАЛИ", Rect2(38, 806, 346, 20), 10, color("muted"))
		centered("+ 2 ДИАГОНАЛИ", Rect2(38, 826, 346, 20), 10, color("muted"))
		panel(Rect2(38, 860, 346, 70), color("inset"), Color(color("border"), 0.65))
		icon("sword", Vector2(65, 895), color("ally"), 0.65)
		text("АРМИЯ  7", Vector2(91, 890), 15, color("text"))
		text("ЛЕНТА  11 / 18", Vector2(91, 913), 12, color("muted"))
		text("×2", Vector2(318, 905), 25, color("accent"), display)
		panel(Rect2(38, 946, 346, 72), Color(color("accent"), 0.09), color("accent_dark"))
		text("ВЫЗОВ ПРИНЯТ", Vector2(55, 973), 11, color("muted"))
		text("30 ЗОЛОТА  •  ×2", Vector2(55, 1000), 19, color("accent"), display)
		text("ВРАГИ +20%", Vector2(254, 997), 11, color("enemy"))

	func _scout() -> void:
		panel(Rect2(422, 144, 920, 146), color("panel"), color("border"), true)
		text("РАЗВЕДКА  /  ПРОТИВНИК ИЗВЕСТЕН", Vector2(442, 174), 15, color("enemy"), display)
		text("НАГРАДА  60", Vector2(1188, 174), 12, color("accent"))
		var names := ["ОРК-КРУШИТЕЛЬ", "ОРК", "ОРК-ЛУЧНИК"]
		var counts := ["1×  •  УР.2  •  450 HP", "4×  •  УР.2  •  150 HP", "3×  •  УР.2  •  30 HP"]
		var textures := ["bruiser", "runner", "enemy_archer"]
		for i in range(3):
			var rect := Rect2(442 + i * 294, 191, 278, 78)
			panel(rect, color("inset"), Color(color("enemy"), 0.30))
			draw_texture_rect(sprites[textures[i]], Rect2(rect.position + Vector2(5, 1), Vector2(74, 74)), false)
			text(names[i], rect.position + Vector2(82, 29), 12, color("text"))
			text(counts[i], rect.position + Vector2(82, 52), 11, color("muted"))
		text("AoE 145  •  КАЖДЫЕ 5 СЕК", Vector2(524, 283), 10, color("enemy"))

	func _unit(id: String, pos: Vector2, ally: bool, level: int, hp: float = 1.0) -> void:
		var unit_color := color("ally") if ally else color("enemy")
		draw_texture_rect(sprites[id], Rect2(pos, Vector2(82, 82)), false)
		var bar := Rect2(pos + Vector2(9, -3), Vector2(64, 6))
		draw_rect(bar, color("inset"))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * hp, bar.size.y)), unit_color)
		centered("Ур.%d" % level, Rect2(pos + Vector2(10, 76), Vector2(62, 16)), 10, color("muted"))

	func _battlefield() -> void:
		var rect := Rect2(422, 306, 920, 350)
		panel(rect, color("inset"), color("border"), true)
		for y in range(340, 646, 48):
			draw_line(Vector2(438, y), Vector2(1326, y), Color(color("text"), 0.025), 1)
		for x in range(454, 1320, 64):
			draw_line(Vector2(x, 322), Vector2(x, 640), Color(color("text"), 0.018), 1)
		text("ВАША АРМИЯ", Vector2(444, 334), 12, color("ally"))
		text("ВРАГИ", Vector2(1250, 334), 12, color("enemy"))
		draw_dashed_line(Vector2(882, 326), Vector2(882, 620), Color(color("accent"), 0.25), 1, 8)
		_unit("guardian", Vector2(522, 375), true, 2)
		_unit("guardian", Vector2(625, 462), true, 1, 0.82)
		_unit("archer", Vector2(470, 520), true, 1)
		_unit("healer", Vector2(690, 355), true, 1)
		_unit("bruiser", Vector2(1110, 380), false, 2, 0.91)
		_unit("runner", Vector2(1015, 490), false, 2)
		_unit("enemy_archer", Vector2(1200, 520), false, 2)
		_unit("runner", Vector2(1190, 340), false, 2, 0.72)
		panel(Rect2(610, 596, 544, 42), Color(color("panel"), 0.94), color("accent_dark"))
		centered("ЛИНИЯ РЫЦАРЕЙ  •  ПРИЗВАН 1 БОЕЦ", Rect2(610, 596, 544, 42), 13, color("accent"))

	func _spells() -> void:
		panel(Rect2(422, 672, 920, 112), color("panel"), color("border"))
		text("КАРТЫ ЗАКЛИНАНИЙ", Vector2(442, 697), 12, color("accent"))
		var names := ["ЛЕЧЕНИЕ", "МЕТЕОР", "СТЕНА", "КУПОЛ"]
		var types := ["НАЖМИ  •  МГНОВЕННАЯ", "ТЯНИ НА ПОЛЕ", "ТЯНИ НА ПОЛЕ", "ТЯНИ НА ПОЛЕ"]
		var icons := ["heal", "meteor", "wall", "dome"]
		for i in range(4):
			var rect := Rect2(442 + i * 221, 709, 207, 58)
			panel(rect, color("inset"), Color(color("accent"), 0.28))
			icon(icons[i], rect.position + Vector2(31, 29), color("accent"), 0.65)
			text(names[i], rect.position + Vector2(61, 24), 13, color("text"))
			text(types[i], rect.position + Vector2(61, 44), 9, color("muted"))

	func _challenges() -> void:
		panel(Rect2(422, 800, 920, 148), color("panel"), color("border"))
		text("ВЫБОР ВЫЗОВА", Vector2(442, 825), 12, color("muted"))
		var titles := ["0  •  50%", "10  •  ×1", "30  •  ×2", "60  •  ×3"]
		var rewards := ["НАГРАДА 30", "НАГРАДА 60", "НАГРАДА 120", "НАГРАДА 180"]
		var risks := ["БЕЗ УСИЛЕНИЯ", "БАЗОВЫЙ РИСК", "ВРАГИ +20%", "ВРАГИ +50%"]
		for i in range(4):
			var selected := i == 2
			var rect := Rect2(442 + i * 221, 838, 207, 90)
			panel(rect, Color(color("selection"), 0.16) if selected else color("inset"), color("selection") if selected else Color(color("border"), 0.72), selected)
			centered(titles[i], Rect2(rect.position + Vector2(0, 6), Vector2(rect.size.x, 26)), 18, color("accent") if selected else color("text"), display)
			centered(rewards[i], Rect2(rect.position + Vector2(0, 38), Vector2(rect.size.x, 20)), 11, color("muted"))
			centered(risks[i], Rect2(rect.position + Vector2(0, 60), Vector2(rect.size.x, 18)), 10, color("enemy") if i > 1 else color("muted"))

	func _footer() -> void:
		panel(Rect2(422, 964, 920, 76), color("panel"), color("border"))
		text("РАЗВЕДКА ЗАВЕРШЕНА  •  СОСТАВ ВРАГОВ ИЗВЕСТЕН", Vector2(442, 991), 12, color("muted"))
		text("Вызов на 30 золота принят. Доступны два призыва и переброс колонки.", Vector2(442, 1018), 13, color("text"))
		button(Rect2(1174, 981, 146, 42), "РЮКЗАК  •  3")

	func _draw() -> void:
		_background()
		_header()
		_phases()
		_ribbon()
		_scout()
		_battlefield()
		_spells()
		_challenges()
		_footer()


func _initialize() -> void:
	call_deferred("_render_all")


func _render_all() -> void:
	root.size = Vector2i(WIDTH, HEIGHT)
	root.content_scale_size = Vector2i(WIDTH, HEIGHT)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	var paths: Array[String] = []
	for direction in DIRECTIONS:
		RenderingServer.set_default_clear_color(Color(str(direction["bg"])))
		var canvas := ConceptCanvas.new()
		root.add_child(canvas)
		canvas.setup(direction)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var path := "%s/%s.png" % [OUTPUT, direction["slug"]]
		var error := root.get_texture().get_image().save_png(path)
		if error != OK:
			push_error("Failed to save %s: %s" % [path, error_string(error)])
			quit(1)
			return
		paths.append(path)
		print("Saved ", path)
		root.remove_child(canvas)
		canvas.queue_free()
		await process_frame
	_make_comparison(paths)
	quit()


func _make_comparison(paths: Array[String]) -> void:
	var sheet := Image.create(2040, 576, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("#080d14"))
	for i in range(paths.size()):
		var image := Image.load_from_file(paths[i])
		image.resize(660, 524, Image.INTERPOLATE_NEAREST)
		sheet.blit_rect(image, Rect2i(0, 0, 660, 524), Vector2i(20 + i * 670, 34))
	var error := sheet.save_png("%s/comparison.png" % OUTPUT)
	if error != OK:
		push_error("Failed to save comparison: %s" % error_string(error))
		quit(1)
		return
	print("Saved %s/comparison.png" % OUTPUT)

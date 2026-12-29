extends Button

const Kit = preload("kit.gd")
signal spell_drag_started(index: int)
signal spell_drag_finished(index: int)
var hand_index := -1
var spell_id := ""
var targeted := false
var _drag_active := false
var art: TextureRect
var caption: Label
var summary: Label
var zoom: Tween
var passive_badge: Label

# Краткая подпись на пергаменте. Полное описание берётся из справочника.
const SHORT_TEXT := {
	"armor_1": "Броня отряда\n+8% на волну",
	"armor_2": "Броня отряда\n+16% на волну",
	"armor_3": "Броня отряда\n+24% на волну",
	"burst": "90 урона всем\nв области",
	"crit_1": "Шанс крита 15%\nУрон ×1,75",
	"crit_2": "Шанс крита 30%\nУрон ×2",
	"crit_3": "Шанс крита 45%\nУрон ×2,25",
	"dome": "Всем под куполом\n−45% урона на 8 с",
	"fire_wall": "16 урона в секунду\nвсем в огне · 9 с",
	"freeze_all": "Заморозка врагов\nна 3 секунды",
	"gravity": "Стягивает бойцов\nСкорость −40%\nна 6 секунд",
	"haste_1": "Скорость атаки\n×1,2 на волну",
	"haste_2": "Скорость атаки\n×1,4 на волну",
	"haste_3": "Скорость атаки\n×1,65 на волну",
	"heal_area": "+55 здоровья всем\nв области,\nвключая врагов",
	"healing_2": "Лечение отряда\n×2 на волну",
	"healing_3": "Лечение отряда\n×3 на волну",
	"healing_4": "Лечение отряда\n×4 на волну",
	"ice": "Скорость −55%\nЗамораживает\nдо 3 врагов",
	"lightning": "6 ударов по 42\nурона по бойцам\nобеих сторон",
	"loot_boost": "+50% добычи\nза волну",
	"meteor": "75 урона через 1 с\nобеим сторонам\nОгонь на 5 с",
	"poison": "7 урона в секунду\nБроня −12%\nна 8 секунд",
	"polymorph": "До 3 врагов станут\nкрестьянами на 5 с",
	"rage": "Урон ×1,5 и рост\nскорости на 8 с",
	"revive_1": "Вернуть 1 бойца\nс 40% здоровья",
	"revive_2": "Вернуть 2 бойцов\nс 40% здоровья",
	"revive_3": "Вернуть 3 бойцов\nс 40% здоровья",
	"shuffle": "Перемещает врагов\nи сбивает атаки",
	"summon_3": "Призвать троих\nсоюзников",
	"summon_5": "Призвать пятерых\nсоюзников",
	"summon_8": "Призвать восьмерых\nсоюзников",
	"summon_demon": "Удар по всем: 40\nДемон до конца\nбоя",
	"summon_necromancer": "Поднимает\nи лечит скелетов\nдо конца боя",
	"summon_lancer": "Призвать орка\nна волке",
	"wall": "На 12 с блокирует\nпуть бойцам\nобеих армий",
	"xp_2": "Опыт отряда\n×2 на волну",
	"xp_3": "Опыт отряда\n×3 на волну",
	"xp_4": "Опыт отряда\n×4 на волну"
}

func _init() -> void:
	custom_minimum_size = Vector2(168,232)
	texture_filter = TEXTURE_FILTER_NEAREST
	for state in ["normal","hover","pressed","disabled","focus","hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	art = Kit.picture("spells","empty",2)
	add_child(art)
	passive_badge = Kit.label("ПАССИВ", 13, Kit.TEXT, true)
	passive_badge.position = Vector2(44, 8)
	passive_badge.size = Vector2(80, 20)
	passive_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	passive_badge.mouse_filter = MOUSE_FILTER_IGNORE
	var badge_style := StyleBoxFlat.new()
	badge_style.bg_color = Kit.INK
	badge_style.set_corner_radius_all(4)
	passive_badge.add_theme_stylebox_override("normal", badge_style)
	add_child(passive_badge)
	caption = Kit.label("",16,Kit.TEXT,true)
	summary = Kit.label("",14,Kit.INK)
	for item in [caption,summary]:
		item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		item.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(item)
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.add_theme_constant_override("line_spacing", -2)
	pivot_offset = Vector2(84,116)
	mouse_entered.connect(_magnify.bind(true))
	mouse_exited.connect(_magnify.bind(false))
	focus_entered.connect(_magnify.bind(true))
	focus_exited.connect(_magnify.bind(false))

func setup(entry: Dictionary, index: int, battle_active: bool, capacity := 5, can_revive := false) -> void:
	hand_index = index
	spell_id = str(entry.get("id","")) if index < capacity else ""
	var used := bool(entry.get("used",false))
	targeted = false
	passive_badge.hide()
	mouse_filter = MOUSE_FILTER_STOP
	disabled = true
	art.modulate = Color.WHITE
	caption.position = Vector2(12,120)
	caption.size = Vector2(144,30)
	summary.position = Vector2(12,157)
	summary.size = Vector2(144,54)
	summary.add_theme_color_override("font_color", Kit.INK)
	if spell_id.is_empty():
		var locked := index >= capacity
		art.texture = Kit.texture("spells","locked" if locked else "empty")
		caption.text = "Слот %d" % (index+1) if locked else "Пусто"
		caption.position.y = 136
		summary.add_theme_color_override("font_color", Kit.MUTED)
		summary.position.y = 164
		summary.text = "Заклинательный зал\nУровень %d" % (index-2) if locked else "Свободное место"
		tooltip_text = summary.text
	else:
		var info: Dictionary = BalanceData.get_data()["spells"][spell_id]
		art.texture = Kit.texture("spells",spell_id)
		caption.text = info.name
		targeted = info.type == "target"
		var passive: bool = info.type == "passive"
		passive_badge.visible = passive
		var waiting: bool = info.get("effect", "") == "revive" and not can_revive
		disabled = used or not battle_active or passive or waiting
		if passive or used or waiting:
			mouse_filter = MOUSE_FILTER_IGNORE
		var action: String = {"target":"На поле","instant":"По нажатию","passive":"Автоматически"}[info.type]
		var details := str(info.description)
		tooltip_text = "%s  ·  %s\n%s" % [caption.text,action,details]
		summary.text = SHORT_TEXT.get(spell_id, action)
		if used:
			summary.text = "Использовано"
			art.modulate = Color(0.7,0.7,0.7)
		elif waiting and battle_active:
			summary.text = "Нет павших\nсоюзников"
			art.modulate = Color(0.7,0.7,0.7)
	var pixels := 17
	while pixels > 11 and caption.get_theme_font("font").get_string_size(caption.text,HORIZONTAL_ALIGNMENT_CENTER,-1,pixels).x > 138:
		pixels -= 1
	caption.add_theme_font_size_override("font_size",pixels)
	mouse_default_cursor_shape = CURSOR_ARROW if disabled else (CURSOR_DRAG if targeted else CURSOR_POINTING_HAND)
	_magnify(false)

func _magnify(on: bool) -> void:
	if not is_inside_tree() or (on and mouse_filter == MOUSE_FILTER_IGNORE):
		return
	if zoom:
		zoom.kill()
	var active := on and not _drag_active and not spell_id.is_empty()
	z_index = 5 if active else 0
	zoom = create_tween()
	zoom.tween_property(self,"scale",Vector2.ONE * (1.10 if active else 1.0),0.12)

func _make_custom_tooltip(value: String) -> Object:
	return Kit.tooltip(value)

func _get_drag_data(_where: Vector2) -> Variant:
	if disabled or not targeted:
		return null
	var ghost := Kit.picture("spells",spell_id)
	ghost.modulate.a = 0.85
	set_drag_preview(ghost)
	_begin_spell_drag()
	return {"type":"spell","hand_index":hand_index}

func _begin_spell_drag() -> void:
	_drag_active = true
	_magnify(false)
	modulate.a = 0.45
	spell_drag_started.emit(hand_index)

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and _drag_active:
		_drag_active = false
		modulate.a = 1.0
		spell_drag_finished.emit(hand_index)

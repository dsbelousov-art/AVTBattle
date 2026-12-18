extends Control

signal selected
const Kit = preload("kit.gd")

var entries: Array[Dictionary] = []
var index := 0
var _offset := 0.0
var _motion: Tween
var _heading := Kit.font()
var _start_y := 0.0

func _init() -> void:
	custom_minimum_size.y = 218
	size_flags_vertical = SIZE_EXPAND_FILL
	clip_contents = true
	focus_mode = FOCUS_ALL
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	tooltip_text = "Колесо мыши, стрелки ↑ ↓ или нажатие на соседний отряд"

func current() -> String:
	return entries[index].id if not entries.is_empty() else ""

func refresh(stock: Array) -> void:
	for entry in entries:
		entry.count = stock.count(entry.id)
	if not entries.is_empty() and entries[index].count == 0:
		turn(1)
	queue_redraw()

func turn(direction: int) -> void:
	if entries.size() < 2:
		return
	for step in range(1,entries.size()):
		var target := posmod(index + step * direction, entries.size())
		if entries[target].count > 0:
			index = target
			if _motion:
				_motion.kill()
			_offset = direction * step
			_motion = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_motion.tween_method(_scroll, _offset, 0.0, 0.18)
			selected.emit()
			return

func _scroll(value: float) -> void:
	_offset = value
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_start_y = event.position.y
			else:
				var delta: float = event.position.y - _start_y
				if absf(delta) > 18:
					turn(-signi(roundi(delta)))
				elif absf(event.position.y - size.y/2) > _pitch()/2:
					turn(1 if event.position.y > size.y/2 else -1)
			accept_event()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			turn(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
			accept_event()
	elif event is InputEventKey and event.pressed and event.keycode in [KEY_UP,KEY_DOWN]:
		turn(1 if event.keycode == KEY_DOWN else -1)
		accept_event()

func _pitch() -> float:
	return (size.y-44)/3.0

func _draw() -> void:
	var w := size.x
	var h := size.y
	var pitch := _pitch()
	var mid := floorf(h/2)
	var font := get_theme_default_font()
	draw_rect(Rect2(Vector2.ZERO,size),Kit.NIGHT)
	if entries.is_empty():
		draw_string(font, Vector2(0,mid),"Нет подкреплений",HORIZONTAL_ALIGNMENT_CENTER,w,16,Kit.MUTED)
		return
	draw_rect(Rect2(0,mid-pitch/2,w,pitch),Color("#293b56"))
	for i in range(-2,3):
		if entries.size() == 1 and i != 0:
			continue
		var distance := i + _offset - roundi(_offset)
		var y := roundf(mid + distance*pitch)
		var item := entries[posmod(index+i-roundi(_offset),entries.size())]
		var main := absf(distance) < 0.5
		var color := Color.WHITE if main else Color(0.84,0.87,0.95)
		if item.count == 0:
			color *= Color(0.55,0.55,0.55)
		var side := floorf(minf(72,pitch-4)*(1.0-0.26*minf(1,absf(distance))))
		draw_texture_rect(item.icon,Rect2(49-side/2,y-side/2,side,side),false,color)
		draw_string(_heading,Vector2(90,y-2),item.caption,HORIZONTAL_ALIGNMENT_LEFT,w-141,20 if main else 18,Kit.TEXT*color)
		draw_string(font,Vector2(90,y+19),item.detail,HORIZONTAL_ALIGNMENT_LEFT,w-141,15,Kit.MUTED*color)
		draw_string(_heading,Vector2(w-54,y+6),"×%d" % item.count,HORIZONTAL_ALIGNMENT_CENTER,48,17,Kit.GOLD*color)
	for d in [-1,1]:
		var edge: float = mid+d*pitch/2
		draw_line(Vector2(0,edge),Vector2(w,edge),Kit.GOLD,2)
		var y := 0.0 if d<0 else h-22
		draw_rect(Rect2(0,y,w,22),Color("#202e44"))
		if entries.size()>1:
			for j in range(5):
				draw_rect(Rect2(w/2-2*j-1,y+10+d*(4-2*j),4*j+2,2),Kit.GOLD)
	draw_rect(Rect2(Vector2.ZERO,size),Color("#50617a"),false,2)

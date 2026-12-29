extends Control

const Gates = preload("gates.gd")
var highlight := -1:
	set(value):
		highlight = value
		queue_redraw()
var rules := ""
var _symbols := {}
var _grid: Array = []
var _wins: Array = []
var _moving := -2
var _time := 0.0
var _duration := 0.0
var _delay := 0.0
var _strip: Array
var _previous: Array = []

func _ready() -> void:
	custom_minimum_size.y = 300
	for id in BalanceData.get_data()["symbols"]:
		if Gates.PARTS.has(id):
			_symbols[id] = Gates.texture(id)
	size_flags_vertical = SIZE_EXPAND_FILL
	clip_contents = true
	_strip = Services.run_state().ribbon
	rules = "Три одинаковых символа по горизонтали, вертикали или диагонали.\nВоин, лучник или шаман: один боец за линию.\nЗолото: наездник и золото. Доблесть: наездник и бонус к урону до конца волны."

func animate(result, lines: Array, column: int) -> void:
	_previous = _grid
	_grid = result.grid
	_wins = lines
	_moving = column
	var timing: Dictionary = BalanceData.get_data().timing
	_duration = timing.muster_seconds
	_delay = timing.muster_column_delay
	var tween := create_tween()
	tween.tween_method(_scroll, 0.0, _duration, _duration)
	await tween.finished
	_moving = -2
	queue_redraw()

func _scroll(value: float) -> void:
	_time = value
	queue_redraw()

func _draw() -> void:
	var pitch := Vector2(size.x / 3, minf(size.y / 3, 104))
	var origin := (size - pitch * 3) / 2
	for col in range(3):
		var stop := _duration - (2-col)*_delay if _moving == -1 else _duration
		var spinning := _moving in [-1,col] and _time < stop
		var travel := pow(1.0 - _time / stop, 1.5) * 10 if spinning else 0.0
		for row in range(-1 if spinning else 0,3):
			var index := row*3+col
			var pos := origin + Vector2(col,row + ceilf(travel)-travel)*pitch
			var box := Rect2(pos,pitch).grow(-1)
			var win := false
			if _moving == -2:
				for line in _wins:
					if index in line.cells:
						win = true
			var reel_row := row + int(ceilf(travel))
			var id := ""
			if _grid.is_empty():
				id = ["guardian","archer","healer","gold","charge","guardian","archer","healer","gold"][index]
			elif reel_row < 3:
				id = _grid[reel_row*3+col]
			elif reel_row >= 10 and not _previous.is_empty():
				id = _previous[(reel_row-10)*3+col]
			else:
				id = _strip[(reel_row*4 + col*5) % _strip.size()]
			if _symbols.has(id):
				draw_texture_rect(_symbols[id],box,false)
			else:
				draw_rect(box,Gates.PLUM)
				draw_rect(box,Gates.BRASS,false,2)
				var title := str(BalanceData.symbol_data(id).name)
				draw_string(get_theme_default_font(),box.position+Vector2(0,box.size.y/2+5),title,HORIZONTAL_ALIGNMENT_CENTER,box.size.x,15,Gates.IVORY)
			if win or highlight == col:
				draw_rect(box,Color("#ffd77644"))
				draw_rect(box,Color("#ffdd82"),false,3)

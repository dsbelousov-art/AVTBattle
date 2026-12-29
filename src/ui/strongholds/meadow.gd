extends Control

const Trim = preload("battle_trim.gd")
const MEADOW := preload("res://assets/strongholds/meadow.png")
var _rim := Trim.trim("landscape")

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR
	custom_minimum_size = Vector2(700,530)
	size_flags_vertical = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_IGNORE

func _draw() -> void:
	# Высоту добавляем в середине поля. Башни и цветы сохраняют пропорции.
	var area := Rect2(Vector2(15,10),size-Vector2(30,20))
	var source := MEADOW.get_size()
	var zoom := minf(area.size.x/source.x,area.size.y/source.y)
	var horizon := roundf(source.y*0.36)
	var flowers := roundf(source.y*0.11)
	var cut := roundf(horizon*zoom)
	var foot := roundf(flowers*zoom)
	draw_texture_rect_region(MEADOW,Rect2(area.position,Vector2(area.size.x,cut)),Rect2(0,0,source.x,horizon))
	draw_texture_rect_region(MEADOW,Rect2(area.position+Vector2(0,cut),Vector2(area.size.x,area.size.y-cut-foot)),Rect2(0,horizon,source.x,source.y-horizon-flowers))
	draw_texture_rect_region(MEADOW,Rect2(area.position.x,area.end.y-foot,area.size.x,foot),Rect2(0,source.y-flowers,source.x,flowers))
	draw_style_box(_rim,Rect2(Vector2.ZERO,size))

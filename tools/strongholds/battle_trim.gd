extends SceneTree

# Упаковка оформления боя. Геометрия масок задана в пикселях исходных атласов.
const Gates = preload("res://src/ui/strongholds/gates.gd")
const Trim = preload("res://src/ui/strongholds/battle_trim.gd")
var sheet := Image.create_empty(1024, 768, false, Image.FORMAT_RGBA8)
var source := preload("res://docs/chaos/concepts/battle-ui/battle-final.png").get_image()

func _initialize() -> void:
	source.convert(Image.FORMAT_RGBA8)
	var icons := preload("res://assets/strongholds/gates.png").get_image()
	icons.convert(Image.FORMAT_RGBA8)
	for key in Gates.PARTS:
		var region := Rect2i(Gates.PARTS[key])
		sheet.blit_rect(icons,region,region.position)
	_icons()
	_cabinet()
	_frames()
	_controls()
	quit(sheet.save_png("res://assets/strongholds/battle_trim.png"))

func _rect(key: String) -> Rect2i:
	if Gates.PARTS.has(key):
		return Rect2i(Gates.PARTS[key])
	return Rect2i(Trim.PARTS[key][0])

# Мягкое покрытие граничных пикселей. За контуром альфа равна нулю.
func _mask(key: String, coverage: Callable) -> void:
	var r := _rect(key)
	for y in r.size.y:
		for x in r.size.x:
			var p := Vector2(x+0.5,y+0.5)
			var pos := r.position + Vector2i(x,y)
			var color := sheet.get_pixelv(pos)
			color.a *= clampf(coverage.call(p),0.0,1.0)
			sheet.set_pixelv(pos,color if color.a > 0 else Color(0,0,0,0))

func _outline(key: String, vertices: Array) -> void:
	var points := PackedVector2Array()
	for i in range(0,vertices.size(),2):
		points.append(Vector2(vertices[i],vertices[i+1]))
	_mask(key,func(p: Vector2):
		var inside := 0
		for delta in [Vector2(-0.25,-0.25),Vector2(0.25,-0.25),Vector2(-0.25,0.25),Vector2(0.25,0.25)]:
			if Geometry2D.is_point_in_polygon(p+delta,points):
				inside += 1
		return inside * 0.25
	)

func _disc(key: String, center: Vector2, radius: float) -> void:
	_mask(key,func(p: Vector2): return radius+0.5-p.distance_to(center))

func _icons() -> void:
	_disc("rune0",Vector2(43,49),43)
	_disc("rune1",Vector2(43,49),43)
	_disc("rune2",Vector2(43,49),43)
	_disc("spent",Vector2(24.5,23.7),23.6)
	_disc("lit",Vector2(24,23.7),23.6)
	_disc("lock",Vector2(24,23.7),23.6)
	_outline("bag",[7,4,10,3,14,5,20,3,23,5,22,12,28,18,27,25,22,28,6,28,1,24,2,16,6,13])
	_outline("coins",[7,47,14,42,24,39,46,39,46,17,56,11,67,8,83,8,94,12,99,17,99,64,92,70,83,74,63,74,59,73,53,78,45,82,21,82,7,74])
	_outline("closed",[7,42,9,29,15,20,25,12,34,12,35,14,82,15,94,14,104,19,111,28,112,39,114,40,114,49,111,51,111,73,113,77,112,85,87,96,72,95,67,93,26,91,23,92,9,91,9,80,10,79,10,57,7,54])
	_outline("open",[9,63,26,56,32,49,17,24,17,18,28,10,38,10,39,12,64,12,70,9,84,10,84,12,108,11,118,17,122,28,122,43,118,53,111,58,111,68,109,70,110,87,112,89,112,99,85,112,73,112,69,109,27,106,23,107,11,106,11,97,13,95,12,73,9,71])
	_mask("lever",func(p: Vector2):
		var ball := 17.8-p.distance_to(Vector2(19.8,18.3))
		var stem := minf(6.7-absf(p.x-18),minf(p.y-23,167-p.y))
		var foot := minf(11.0-absf(p.x-13),7.3-absf(p.y-160))
		return maxf(ball,maxf(stem,foot))+0.5
	)
	for key in ["guardian","archer","healer","gold","charge"]:
		var size := Vector2(_rect(key).size)
		_mask(key,func(p: Vector2):
			var edge := p.min(size-p)
			return edge.x+edge.y-7.5
		)

func _notched_button(key: String, inset: Vector2, radius: float) -> void:
	var size := Vector2(_rect(key).size)
	_mask(key,func(p: Vector2):
		var edge := p.min(size-p)-inset
		return minf(minf(edge.x,edge.y),edge.length()-radius)+0.5
	)

func _controls() -> void:
	for key in ["exit","settings","sound","redraw","button"]:
		_notched_button(key,Vector2(1.3,1.7),7.3)
	_outline("fight",[1,34,24,1,247,1,267,32,267,35,247,66,23,66])
	_outline("phase",[1,22,20,3,139,3,159,22,140,41,20,41])
	_outline("current",[0,22,19,2,123,2,142,22,123,42,19,42])
	_mask("joint",func(p: Vector2):
		var edge := absf(p.y-22.0)
		return minf(13.5-edge,4.0+maxf(0,edge-5.0)-absf(p.x-11.0))
	)
	_mask("rail",func(p: Vector2):
		return minf(6.0-absf(p.y-6.5),239-p.x-absf(p.y-6.5))
	)
	_mask("divider",func(p: Vector2):
		return maxf(2.1-absf(p.y-10.4),9.5-absf(p.x-55)-absf(p.y-10.0))
	)
	_mask("chain",func(p: Vector2): return 3.8-absf(p.y-25.0))

# Правая стойка в макете прижата к полю. Берём обе стойки с левого края.
func _cabinet() -> void:
	var r := _rect("cabinet")
	sheet.blit_rect(source,Rect2i(10,50,316,204),r.position)
	sheet.blit_rect(source,Rect2i(10,470,316,24),r.position+Vector2i(0,204))
	sheet.blit_rect(source,Rect2i(10,874,316,64),r.position+Vector2i(0,228))
	# Сводим складки плаща и края пергамента до начала надписи.
	for y in range(132,292):
		for x in 52:
			var pos := r.position + Vector2i(315-x,y)
			var left := sheet.get_pixelv(r.position+Vector2i(x,y))
			var weight := smoothstep(132,148,y)*(1.0-smoothstep(40,52,x))
			sheet.set_pixelv(pos,left.lerp(sheet.get_pixelv(pos),1.0-weight))
	_mask("cabinet",func(p: Vector2):
		var side := minf(p.x,316-p.x)
		if p.y < 24:
			var hood := 14.0-Vector2((p.x-165)*0.45,p.y-15).length()
			return maxf(hood,minf(p.y-4.5,p.y+side-10.0))
		if p.y < 170:
			return minf(1,side)
		# Полупрозрачные тени вдоль стоек и за планками вместо прямоугольных срезов.
		var post := smoothstep(0,6,side)*(1.0-smoothstep(26,32,side))
		var plaque := 1.0-smoothstep(170,176,p.y)
		var foot := smoothstep(277,281,p.y)*(1.0-smoothstep(32,37,side))*smoothstep(1,5,side)
		return maxf(maxf(post,plaque),foot)*(1.0-smoothstep(288,291,p.y))
	)
	var studs := _rect("studs")
	var stud := source.get_region(Rect2i(10,636,32,40))
	sheet.blit_rect(stud,Rect2i(0,0,32,40),studs.position)
	stud.flip_x()
	sheet.blit_rect(stud,Rect2i(0,0,32,40),studs.position+Vector2i(33,0))
	_mask("studs",func(p: Vector2):
		var edge := minf(p.x,65-p.x)
		var d := Vector2(absf(edge-17),absf(p.y-19))
		return (1.0-smoothstep(12,16,d.x))*(1.0-smoothstep(14,19,d.y))*(1.0-smoothstep(23,28,d.x+d.y))
	)

# Верхнюю и нижнюю планки берём с одной высоты по обеим сторонам.
func _frames() -> void:
	for strip in [
		["phase",1,[337,418],[1570,1649]],
		["current",1,[637,710],[879,949]],
		["joint",1,[1272,1296]],
		["button",877,[42,97],[246,301]],
		["divider",797,[467,577]],
		["chain",547,[99,116]],
		["rail",925,[383,622]],
	]:
		var r := _rect(strip[0])
		var at := r.position
		for span in strip.slice(2):
			var rect := Rect2i(span[0],strip[1],span[1]-span[0],r.size.y)
			sheet.blit_rect(source,rect,at)
			at.x += rect.size.x
	var rim := _rect("landscape")
	for band in [[0,52,69],[69,340,23],[92,671,69]]:
		var pos := rim.position + Vector2i(0,band[0])
		sheet.blit_rect(source,Rect2i(326,band[1],69,band[2]),pos)
		sheet.blit_rect(source,Rect2i(1596,band[1],70,band[2]),pos+Vector2i(69,0))
	_mask("landscape",func(p: Vector2):
		var edge := p.min(Vector2(139,161)-p)
		var corner := maxf(0,54.0-edge.x-edge.y)
		return minf(edge.x+edge.y-7.5,maxf(corner,maxf(16.0-edge.x,12.5-edge.y)))
	)
	# Симметричная рамка поверх иллюстрации и подписи. Центр свободен от надписей.
	var spell := _rect("spell")
	var right := source.get_region(Rect2i(1638,747,27,177))
	sheet.blit_rect(right,Rect2i(0,0,27,177),spell.position+Vector2i(27,0))
	right.flip_x()
	sheet.blit_rect(right,Rect2i(0,0,27,177),spell.position)
	_mask("spell",func(p: Vector2):
		var edge := p.min(Vector2(54,177)-p)
		var inner := maxf(10.0-minf(edge.x,edge.y),31.0-edge.x-edge.y)
		var outer := minf(minf(edge.x,edge.y)-1.0,edge.x+edge.y-13.0)
		return minf(inner,outer)
	)

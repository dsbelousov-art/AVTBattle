# Isolated review matches. Numbers are one-based indices in review/roster.js.
extends SceneTree

const FPS := 15
const WIDTH := 720
const HEIGHT := 360
const OUT := "res://docs/chaos/review/fights/"
const MODELS := ["", "swarmer","enemy_archer","armored","runner","priest_light","bruiser","berserker","orc_king","guardian","archer","guardian","archer","guardian","lancer","healer","healer","healer","lancer","archer"]
const SUMMONS := {9:"raised_guard",10:"raised_bow",18:"abyss_demon",19:"wraith"}
const MATCHES := [
	["Вилы против копья", [[11,344,180],[1,556,180]]],
	["Лучник против щита", [[12,297,200],[3,603,134]]],
	["Волк и Гончая", [[14,310,175],[4,590,175]]],
	["Лечение на передовой", [[15,290,210],[11,388,147],[6,588,159]]],
	["Ярость Барона", [[13,344,174],[7,556,174]]],
	["Удар Инквизитора", [[12,263,211],[13,384,146],[8,585,169]]],
	["Огонь под обстрелом", [[16,336,159],[2,564,196]]],
	["Лёд против Гончей", [[17,316,180],[4,584,163]]],
	["Свет Рассвета", [[18,273,210],[3,504,127],[5,616,198]]],
	["Два щита", [[9,349,173],[3,551,173]]],
	["Выстрел из-за могилы", [[10,304,175],[3,596,175]]],
	["Кулаки против секиры", [[18,360,175],[7,598,175],[4,88,175]]],
	["Призыв мёртвых", [[19,323,175],[6,577,147]]],
	["Секира против меча", [[13,337,170],[3,563,170]]],
	["Схватка двух отрядов", [[14,345,222],[11,388,122],[12,229,177],[3,560,126],[4,615,213],[2,702,162]]],
]

class ReviewField extends "res://src/ui/battle_field.gd":
	func _update_hover(_point: Vector2) -> void:
		pass

func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(WIDTH, HEIGHT)
	var catalog := []
	var subset := OS.get_cmdline_user_args()
	if not subset.is_empty():
		var data := FileAccess.get_file_as_string(OUT+"matches.js")
		catalog = JSON.parse_string(data.trim_prefix("const matches=").strip_edges().trim_suffix(";"))
	catalog.resize(MATCHES.size())
	for index in MATCHES.size():
		if not subset.is_empty() and not str(index+1) in subset:
			continue
		var scene: Dictionary = await record(index)
		catalog[index] = scene
		UnitAnimation._cache.clear()
		await process_frame
	if not catalog.has(null):
		var file := FileAccess.open(OUT+"matches.js", FileAccess.WRITE)
		file.store_string("const matches="+JSON.stringify(catalog)+";\n")
		file.close()
	quit()

func record(index: int) -> Dictionary:
	seed(4242+index)
	var scene: Array = MATCHES[index]
	var code := "%02d" % (index+1)
	var field := ReviewField.new()
	field.size = Vector2(900,340)
	root.add_child(field)
	var battle := BattleSystem.new()
	var allies := []
	var enemies := []
	var actors := {}
	for spec in scene[1]:
		var num: int = spec[0]
		var side := "enemy" if num<=8 else "ally"
		var model := UnitInstance.new(UnitData.new(MODELS[num],side),Vector2(spec[1],spec[2]))
		if num == 13:
			model.set_progress(3,0.0,9999)
		if num in [16,17]:
			model.equipment["weapon"] = {"type_id":"fire_staff" if num==16 else "ice_staff"}
		if num in SUMMONS:
			model = UnitInstance.summoned(SUMMONS[num], model.position)
		if index == 8 and num == 3:
			model.hp -= 8.0
		if index == 4 and num == 7:
			model.hp = model.data.max_hp * .51
		actors[model.uid] = num
		(allies if side=="ally" else enemies).append(model)
	battle.setup(allies,enemies)
	# The current necromancer raises actual casualties. Start with two bodies
	# from the previous exchange, without staging any attacks or deaths.
	if index == 12:
		for spec in [["enemy_archer", Vector2(388,222)], ["armored", Vector2(434,135)]]:
			var body := UnitInstance.new(UnitData.new(spec[0], "enemy"),spec[1])
			body.hp = 0.0
			battle.units.append(body)
	field.set_battle(battle)
	field.set_units(allies,enemies)
	var sheet := Image.create(WIDTH*9,HEIGHT*10,false,Image.FORMAT_RGB8)
	var thumb := Image.create(324*9,162*10,false,Image.FORMAT_RGB8)
	var markers := []
	var camera := Vector2(450,165)
	var zoom := 1.45
	var count := 0
	var end := 90
	for tick in 90:
		if tick>=end:
			break
		battle.step(1.0/FPS)
		for actor in allies:
			if not actors.has(actor.uid) and actor.summon_kind in SUMMONS.values():
				actors[actor.uid] = SUMMONS.find_key(actor.summon_kind)
		for event in battle.drain_events():
			var n: int = actors.get(event.source,0)
			if event.kind in ["attack","aoe","summon","heal","death","enrage","block","slow"]:
				markers.append([tick,n if event.kind!="death" else actors.get(event.target,0),event.kind])
			field.handle_event(event)
		if battle.finished:
			end=mini(end,tick+19)
		await process_frame
		var bounds := Rect2(allies[0].position,Vector2.ZERO)
		for unit in allies+enemies:
			bounds=bounds.expand(unit.position)
		if index == 5:
			bounds = bounds.expand(enemies[0].position - Vector2(0, 40))
		var center := bounds.get_center()-Vector2(0,12)
		var desired := minf(2.42, WIDTH/(bounds.size.x+146.0))
		desired=minf(desired,HEIGHT/(bounds.size.y+130.0))
		camera=camera.lerp(center,1.0 if tick==0 else .19)
		zoom=lerpf(zoom,desired,1.0 if tick==0 else .14)
		root.canvas_transform=Transform2D(0,Vector2(WIDTH,HEIGHT)*.5).scaled_local(Vector2.ONE*zoom).translated_local(-camera)
		RenderingServer.force_draw()
		var frame := root.get_texture().get_image()
		frame.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(frame,Rect2i(0,0,WIDTH,HEIGHT),Vector2i(tick%9*WIDTH,floori(tick/9.0)*HEIGHT))
		frame.resize(324,162,Image.INTERPOLATE_LANCZOS)
		thumb.blit_rect(frame,Rect2i(0,0,324,162),Vector2i(tick%9*324,floori(tick/9.0)*162))
		count+=1
	field.free()
	var result := sheet.save_jpg(OUT+code+".jpg",.91)
	assert(result==OK)
	result=thumb.save_jpg(OUT+code+"-small.jpg",.85)
	assert(result==OK)
	print(code," ",scene[0]," ",count," frames ",markers)
	return {"code":code,"title":scene[0],"units":actors.values(),"frames":count,"events":markers}

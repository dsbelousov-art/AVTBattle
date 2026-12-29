extends Control

const Kit = preload("kit.gd")
const Card = preload("card.gd")
const SECTIONS := ["Комплект","Заклинания","Пиктограммы"]
var board := Control.new()
var content := Control.new()
var book: Array
var page := 0
var slots := 3
var section := 0
var status: Label
var hand: Array = []
var tabs: Array = []

func place(parent: Control, child: Control, x: int, y: int, w := 0, h := 0) -> Control:
	parent.add_child(child)
	child.position = Vector2(x,y)
	child.size = Vector2(w,h)
	return child

func title(x: int,y: int,s: String) -> void:
	place(content,Kit.label(s,22,Kit.TEXT,true),x,y)

func note(x: int,y: int,s: String) -> void:
	place(content,Kit.label(s,16,Kit.MUTED),x,y)

func action(x: int,y: int,w: int,s: String,callback: Callable) -> Button:
	var btn := Kit.button(s)
	place(content,btn,x,y,w,42)
	btn.pressed.connect(callback)
	return btn

func _ready() -> void:
	if get_parent() == get_tree().root:
		get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		get_window().min_size = Vector2i(1200,690)
	texture_filter = TEXTURE_FILTER_NEAREST
	var bg := ColorRect.new()
	bg.color = Kit.NIGHT
	add_child(bg)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	place(self,board,0,0,1200,690)
	resized.connect(_center)
	_center()
	place(board,Kit.panel("oak"),0,0,1200,94)
	place(board,Kit.panel(),7,7,1186,80)
	place(board,Kit.picture("crest","strongholds"),30,21)
	place(board,Kit.label("Властелин Хаоса",30,Kit.TEXT,true),90,15)
	place(board,Kit.label("ТРИ ТВЕРДЫНИ     /     МАСТЕРСКАЯ ИНТЕРФЕЙСА",13,Kit.GOLD),92,57)
	for i in range(3):
		var btn := Kit.button(SECTIONS[i])
		place(board,btn,554+i*210,24,202,46)
		btn.pressed.connect(show_section.bind(i))
		tabs.append(btn)
	place(board,content,0,102,1200,588)
	book = ["heal_area","meteor","wall","rage","armor_1"]
	for id in Kit.Atlas.SHEETS.spells.ids:
		if id in BalanceData.get_data()["spells"] and not book.has(id):
			book.append(id)
	show_section(0)

func _center() -> void:
	board.position = ((size-board.size)/2).round()

func show_section(which: int) -> void:
	section = which
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	hand.clear()
	for i in range(tabs.size()):
		tabs[i].modulate = Color.WHITE if i==which else Color(0.73,0.79,0.89)
	match which:
		0: _overview()
		1: _library()
		2: _badges()

func _overview() -> void:
	place(content,Kit.panel(),0,0,452,274)
	title(24,18,"Врата Хаоса")
	var names := ["Орки-воины","Орки-лучники","Шаманы","Золото","Доблесть"]
	for i in range(5):
		var x := 22+82*i
		place(content,Kit.panel("iron"),x,62,80,86)
		place(content,Kit.picture("recruits",Kit.Atlas.SHEETS.recruits.ids[i],2),x+4,69)
		var label := Kit.label(names[i],15,Kit.TEXT)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		place(content,label,x,151,80,22)
	place(content,Kit.separator(),20,188,410,1)
	place(content,Kit.label("Здоровье",16,Kit.MUTED),24,206)
	place(content,Kit.meter(78,100),132,212,214,13)
	place(content,Kit.label("78 / 100",16,Kit.GREEN),358,206)
	place(content,Kit.label("Опыт",16,Kit.MUTED),24,236)
	place(content,Kit.meter(46,80,Kit.GOLD),132,242,214,13)
	place(content,Kit.label("46 / 80",16,Kit.GOLD),358,236)
	place(content,Kit.panel(),462,0,738,274)
	title(486,18,"Приказы и ресурсы")
	var btn := action(486,63,208,"Призвать",_toggle_order)
	btn.tooltip_text = "Проверить изменение состояния кнопки"
	action(706,63,208,"Пиктограммы",show_section.bind(2))
	var locked := Kit.button("Недоступно")
	locked.disabled = true
	place(content,locked,926,63,246,42)
	status = Kit.label("Нажмите «Призвать», чтобы проверить отклик.",16,Kit.MUTED)
	place(content,status,488,120)
	place(content,Kit.separator(),488,162,678,1)
	for i in range(4):
		var x := 490+i*171
		place(content,Kit.picture("icons",Kit.Atlas.SHEETS.icons.ids[i]),x,193)
		place(content,Kit.label(["Золото","Защита","Зелья","Огонь"][i],15,Kit.MUTED),x+49,188)
		place(content,Kit.label(["184","32","5","12"][i],22,Kit.TEXT,true),x+49,209)
	place(content,Kit.panel(),0,284,1200,304)
	_hand(304,320,0,slots)
	title(24,310,"Заклинательный зал")
	note(24,358,"Открыто мест   %d / 5" % slots)
	action(24,402,242,"Открыть место" if slots < 5 else "Сбросить",_capacity)
	action(24,458,242,"Все заклинания",show_section.bind(1))
	note(24,525,"Проба без покупки навыков")

func _capacity() -> void:
	slots = 3 if slots==5 else slots+1
	show_section(0)

func _toggle_order() -> void:
	status.text = "Отряд готов к бою." if status.text != "Отряд готов к бою." else "Ожидание приказа."
	status.add_theme_color_override("font_color",Kit.GREEN)

func _hand(x: int,y: int,start: int,capacity: int) -> void:
	for i in range(5):
		var card := Card.new()
		place(content,card,x+i*176,y)
		hand.append(card)
		card.setup({"id":book[start+i]} if start+i<book.size() else {},i,true,capacity)
		card.pressed.connect(_use.bind(i))
		card.spell_drag_started.connect(_drag.bind(true))
		card.spell_drag_finished.connect(_drag.bind(false))

func _library() -> void:
	place(content,Kit.panel(),0,0,1200,588)
	title(30,26,"Книга заклинаний")
	note(30,68,"Наведите на карту для подробностей. Мгновенные заклинания применяются щелчком.")
	action(724,28,150,"Назад",_turn.bind(-1))
	note(915,39,"%d / %d" % [page+1,ceili(book.size()/5.0)])
	action(1008,28,152,"Далее",_turn.bind(1))
	_hand(160,123,page*5,5)
	var target := Kit.panel("iron")
	target.mouse_filter = MOUSE_FILTER_STOP
	place(content,target,40,396,1120,152)
	target.set_drag_forwarding(Callable(),_can_drop,_drop)
	status = Kit.label("Перетащите сюда карту с выбором области",21,Kit.TEXT,true)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.mouse_filter = MOUSE_FILTER_IGNORE
	place(target,status,0,36,1120,44)
	var hint := Kit.label("Проверка управления без расхода карт в кампании",16,Kit.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.mouse_filter = MOUSE_FILTER_IGNORE
	place(target,hint,0,86,1120,24)

func _turn(step: int) -> void:
	page = posmod(page+step,ceili(book.size()/5.0))
	show_section(1)

func _drag(_index: int,active: bool) -> void:
	status.add_theme_color_override("font_color",Kit.GOLD if active else Kit.TEXT)

func _can_drop(_at: Vector2,payload: Variant) -> bool:
	return payload is Dictionary and payload.get("type")=="spell" and payload.get("hand_index",-1) in range(hand.size())

func _drop(at: Vector2,payload: Variant) -> void:
	if _can_drop(at,payload):
		_use(payload.hand_index,true)

func _use(index: int, dropped := false) -> void:
	var card: Card = hand[index]
	if card.disabled:
		return
	if card.targeted and not dropped:
		status.text = "Перетащите карту в область применения." if section == 1 else "Проверить применение можно в книге заклинаний."
		return
	status.text = "Применено заклинание «%s»" % card.caption.text
	card.setup({"id":card.spell_id,"used":true},index,true)

func _badges() -> void:
	var data := BalanceData.get_data()
	var groups := [data.meta.upgrades,data.loot.affixes,data.loot.rarities,{"gold":{"name":"Золото"},"treasury":{"name":"Казна"},"experience":{"name":"Опыт"},"army":{"name":"Войско"},"wave":{"name":"Волна"}}]
	for j in range(4):
		var x := [0,610,610,906][j] as int
		var y := 0 if j<2 else 300
		place(content,Kit.panel(),x,y,[600,590,286,294][j],[588,290,288,288][j])
		title(x+20,y+13,["Казна","Характеристики","Редкости","Ресурсы"][j])
		var i := 0
		for key in groups[j]:
			var u: int = x+18+(i%2)*286 if j<2 else x+18
			var v: int = y+53+(floori(i/2.0) if j<2 else i)*(49 if j==0 else 45)
			var id: String = ["meta_","stat_","rarity_","resource_"][j]+key
			place(content,Kit.picture("badges",id),u,v)
			var tag := Kit.label(groups[j][key].name,16)
			tag.tooltip_text = groups[j][key].get("description","")
			place(content,tag,u+42,v+5)
			i+=1

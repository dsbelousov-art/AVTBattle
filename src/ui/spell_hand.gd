class_name SpellHand
extends PanelContainer

signal spell_requested(index: int)
signal spell_targeting_started(index: int)

var battle_active: bool = false
var _cards: Array = []
var _title: Label

func _ready() -> void:
	add_theme_stylebox_override("panel", UITheme.style(UITheme.PANEL))
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 5)
	add_child(content)
	_title = UITheme.label("", 12, UITheme.GOLD)
	content.add_child(_title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	content.add_child(row)
	for index in range(int(BalanceData.get_data()["spell_shop"]["hand_size"])):
		var card := SpellCard.new()
		row.add_child(card)
		card.pressed.connect(func() -> void: spell_requested.emit(index))
		card.button_down.connect(func() -> void:
			if card.disabled or index >= RunState.spell_hand.size():
				return
			var data := MagicSystem.spell_data(str(RunState.spell_hand[index]["id"]))
			if data.get("type", "") == "target":
				spell_targeting_started.emit(index)
		)
		_cards.append(card)
	var hint := UITheme.label("Пассивные — автоматически  •  Мгновенные — нажатие  •  Полевые — перетащить на бой", 11, UITheme.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(hint)
	EventBus.spells_changed.connect(refresh)
	refresh()

func set_battle_active(value: bool) -> void:
	battle_active = value
	refresh()

func refresh() -> void:
	if _title == null:
		return
	_title.text = "КАРТЫ ЗАКЛИНАНИЙ  •  %d / 5" % RunState.spell_hand.size()
	for index in range(_cards.size()):
		var entry: Dictionary = RunState.spell_hand[index] if index < RunState.spell_hand.size() else {}
		_cards[index].setup(entry, index, battle_active)

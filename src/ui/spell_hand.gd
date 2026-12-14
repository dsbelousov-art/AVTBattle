class_name SpellHand
extends PanelContainer

signal spell_requested(index: int)
signal spell_targeting_started(index: int)
signal spell_targeting_finished(index: int)

var battle_active: bool = false
var _cards: Array = []
var _title: Label
var _row: HBoxContainer

func _ready() -> void:
	add_theme_stylebox_override("panel", UITheme.style(UITheme.PANEL))
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 5)
	add_child(content)
	_title = UITheme.label("", 12, UITheme.GOLD)
	content.add_child(_title)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 7)
	content.add_child(_row)
	_sync_slots(RunState.max_spell_hand())
	var hint := UITheme.label("Пассивные — автоматически  •  Мгновенные — нажатие  •  Полевые — перетащить на бой", 11, UITheme.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(hint)
	EventBus.spells_changed.connect(refresh)
	refresh()

func _sync_slots(target: int) -> void:
	while _cards.size() < target:
		var index := _cards.size()
		var card := SpellCard.new()
		_row.add_child(card)
		card.pressed.connect(func() -> void: spell_requested.emit(index))
		card.spell_drag_started.connect(func(drag_index: int) -> void: spell_targeting_started.emit(drag_index))
		card.spell_drag_finished.connect(func(drag_index: int) -> void: spell_targeting_finished.emit(drag_index))
		_cards.append(card)
	while _cards.size() > target:
		var extra: SpellCard = _cards.pop_back()
		_row.remove_child(extra)
		extra.queue_free()

func set_battle_active(value: bool) -> void:
	battle_active = value
	refresh()

func refresh() -> void:
	if _title == null:
		return
	_sync_slots(RunState.max_spell_hand())
	_title.text = "КАРТЫ ЗАКЛИНАНИЙ  •  %d / %d" % [RunState.spell_hand.size(), RunState.max_spell_hand()]
	for index in range(_cards.size()):
		var entry: Dictionary = RunState.spell_hand[index] if index < RunState.spell_hand.size() else {}
		_cards[index].setup(entry, index, battle_active)

class_name SpellHand
extends PanelContainer

signal spell_requested(index: int)
signal spell_targeting_started(index: int)
signal spell_targeting_finished(index: int)

const UI = preload("strongholds/campaign.gd")
var battle_active := false
var _cards: Array[SpellCard] = []

func _ready() -> void:
	add_theme_stylebox_override("panel",UI.border("slate",12))
	var row := UI.row(self,6)
	for i in range(5):
		var slot := CenterContainer.new()
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(slot)
		var card := SpellCard.new()
		slot.add_child(card)
		card.pressed.connect(spell_requested.emit.bind(i))
		card.spell_drag_started.connect(spell_targeting_started.emit)
		card.spell_drag_finished.connect(spell_targeting_finished.emit)
		_cards.append(card)
	EventBus.spells_changed.connect(refresh)
	refresh()

func set_battle_active(value: bool) -> void:
	if battle_active != value:
		battle_active = value
		refresh()

func refresh() -> void:
	for i in range(_cards.size()):
		var entry: Dictionary = RunState.spell_hand[i] if i < RunState.spell_hand.size() else {}
		_cards[i].setup(entry,i,battle_active,RunState.max_spell_hand())

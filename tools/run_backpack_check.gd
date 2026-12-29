extends SceneTree

const Bag := preload("res://src/systems/run_backpack.gd")
const State := preload("res://src/core/run_state.gd")
const PRICES := {"green": 7, "blue": 13}

# UID -> условное описание экземпляра для группировки и сортировок.
const FIXTURES := {
	1: ["B", "axe", 1, "fire"],
	2: ["B", "axe", 1, "fire"],
	3: ["B", "axe", 1, "ice"],
	4: ["A", "bow", 0, "power"],
	5: ["", "charm", 1, ""],
	6: ["B", "axe", 0, "power"],
}

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for scenario in [_stacks, _sale_and_transfer, _victory_and_retry, _defeat]:
		if scenario.call() != true:
			_check(false, "%s interrupted" % scenario.get_method())
	if failures == 0:
		print("AVT-39 backpack OK")
	quit(1 if failures else 0)

func _check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)

func _item(uid: int, quality := "blue") -> Dictionary:
	return {"uid": uid, "quality": quality}

func _identity(item: Dictionary) -> Array:
	return FIXTURES[item.uid]

func _ids(items: Array) -> Array:
	return items.map(func(item: Dictionary) -> int: return item.uid)

func _stacks() -> bool:
	var bag := [_item(1), _item(3), _item(4, "green"), _item(5), _item(2), _item(6, "green")]
	var expected := [[5, 4, 1, 3, 6], [1, 3, 6, 4, 5], [4, 6, 1, 3, 5]]
	for column in range(3):
		var order := func(item: Dictionary) -> Variant: return FIXTURES[item.uid][column]
		var groups := Bag.stacks(bag, _identity, order)
		var heads := groups.map(func(group: Array) -> int: return group[0].uid)
		_check(heads == expected[column], "Order by fixture column %d" % column)
		_check(_ids(groups[heads.find(1)]) == [1, 2], "Only identical copies stack")
	_check(_ids(bag) == [1, 3, 4, 5, 2, 6], "View preserves original order")
	var many := []
	for uid in range(1, 10001):
		many.append(_item(uid))
	var single := Bag.stacks(many, func(_data): return "same", func(_data): return 0)
	_check(single.size() == 1 and single[0].size() == 10000, "Large stack")
	var separate := Bag.stacks(many, func(data): return data.uid, func(data): return data.uid)
	_check(separate.size() == 10000, "Many distinct items")
	return true

func _sale_and_transfer() -> bool:
	var bag := [_item(1), _item(2), _item(3), _item(4, "green")]
	var equipment := {"weapon": _item(6, "green")}
	var roster := [{"equipment": equipment}]
	# Fixture имитирует уже разрешённую замену и снятие.
	var replacement := Bag.take(bag, 2)
	bag.append(equipment.weapon)
	equipment.weapon = replacement
	_check(_ids(bag) == [1, 3, 4, 6] and equipment.weapon.uid == 2, "Swap one copy")
	_check(Bag.sell(bag, roster, 2, PRICES) == 0, "Equipped copy protected")
	var stale_bag := [_item(2)]
	_check(Bag.sell(stale_bag, roster, 2, PRICES) == 0 and stale_bag.size() == 1, "Conflicting ownership")
	_check(Bag.sell(bag, roster, 1, PRICES) == 13 and _ids(bag) == [3, 4, 6], "Sell one copy")
	_check(Bag.sell(bag, roster, 1, PRICES) == 0, "Cannot sell twice")
	_check(Bag.sell(bag, roster, 3, PRICES) == 13, "Suffix does not affect price")
	_check(Bag.sell(bag, roster, 4, {}) == 0 and _ids(bag) == [4, 6], "Missing price")
	_check(Bag.sell(bag, roster, 4, PRICES) == 7, "Other rarity")
	bag.append(equipment["weapon"])
	equipment.erase("weapon")
	_check(_ids(bag) == [6, 2] and equipment.is_empty(), "Unequip")
	return true

func _fighter(id: String, equipment: Dictionary, hp: float) -> UnitInstance:
	var unit := UnitInstance.new()
	unit.data = UnitData.new()
	unit.data.id = id
	unit.side = "ally"
	unit.hp = hp
	unit.equipment = equipment.duplicate(true)
	return unit

func _victory_and_retry() -> bool:
	var state := State.new()
	var fallen := _fighter("a", {"weapon": _item(2), "amulet": _item(5)}, 1)
	var revived := _fighter("b", {"weapon": _item(3), "amulet": _item(7)}, 1)
	var other := _fighter("c", {"weapon": _item(4, "green"), "amulet": _item(8)}, 1)
	var allies := [fallen, revived, other]
	var army := ArmySaveSystem.new()
	state.army_roster = army.snapshot(allies)
	state.backpack = [_item(1)]
	state.retries_left = 2
	state.next_item_uid = 9
	state.gold = 12
	state.store_wave_snapshot()
	var original := state.wave_snapshot.duplicate(true)
	fallen.hp = 0
	other.hp = 0
	revived.hp = 0
	_check(revived.can_revive(), "Revival before victory")
	revived.hp = 1
	var summon := _fighter("temporary", {"weapon": _item(10)}, 0)
	summon.summon_kind = "temporary"
	allies.append(summon)
	var returned := Bag.recover_after_victory(state.backpack, allies)
	state.army_roster = army.snapshot(allies)
	_check(_ids(returned) == [2, 5, 4, 8], "Both items from each dead ally")
	_check(state.army_roster.size() == 1 and state.army_roster[0].equipment == original.army_roster[1].equipment, "Revived owner keeps both")
	_check(Bag.recover_after_victory(state.backpack, allies).is_empty(), "Repeat victory")
	var stale := _fighter("a", original.army_roster[0].equipment, 0)
	_check(Bag.recover_after_victory(state.backpack, [stale]).is_empty(), "Repeated report with same UIDs")
	_check(_ids(state.backpack) == [1, 2, 5, 4, 8], "No duplicate returns")
	state.gold += Bag.sell(state.backpack, state.army_roster, 2, PRICES)
	state.next_item_uid += 1
	for attempt in range(2):
		_check(state.retry_wave(), "Retry %d" % attempt)
		_check(state.army_roster == original.army_roster and state.backpack == original.backpack, "Restore owners and bag")
		_check(state.gold == 12 and state.next_item_uid == 9, "Roll back proceeds and UID")
		var replay := _fighter("a", state.army_roster[0].equipment, 0)
		Bag.recover_after_victory(state.backpack, [replay])
		_check(_ids(state.backpack) == [1, 2, 5], "Replay recovers once from restored equipment")
		state.army_roster[0].equipment.weapon.uid = 99
		state.backpack[0].uid = 98
		_check(state.wave_snapshot == original, "Deep snapshot")
	_check(not state.retry_wave(), "No extra retry")
	state.free()
	return true

func _defeat() -> bool:
	var state := State.new()
	state.backpack = [_item(1)]
	state.army_roster = [{"equipment": {"weapon": _item(2), "amulet": _item(5)}}]
	state.pending_loot = [1]
	state.final_army = state.army_roster.duplicate(true)
	state.loot_report = {"drops": [_item(1)]}
	state.retries_left = 1
	state.store_wave_snapshot()
	Bag.discard_run_loot(state)
	_check(state.final_army[0].equipment.is_empty(), "Clear end-of-run equipment")
	_check(state.backpack.is_empty() and state.army_roster[0].equipment.is_empty(), "Lose run items")
	_check(state.pending_loot.is_empty() and state.loot_report.is_empty(), "Clear pending loot")
	_check(not state.retry_wave(), "Final defeat prevents restoration")
	state.free()
	return true

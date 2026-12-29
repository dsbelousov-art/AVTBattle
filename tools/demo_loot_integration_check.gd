extends SceneTree

const Bag := preload("res://src/systems/run_backpack.gd")
const PRICES := {"blue": 7}

var rules := DemoEquipment.new(
	{"sword": {"test_fire": "special", "test_hp": "stat", "test_speed": "stat"}},
	{"test_amulet": false}
)
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var game := root.get_node("GameState")
	var original: ArmySaveSystem = game.meta_save
	var file_id := "avt38_39_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var save := DemoArmySave.new(file_id, rules)
	game.meta_save = save
	var completed := _scenario(game, file_id)
	game.meta_save = original
	_check(DirAccess.remove_absolute(ProjectSettings.globalize_path(save.save_path)) == OK, "Remove fixture")
	if completed and failures == 0:
		print("AVT-38/39 integration OK")
		quit(0)
	else:
		quit(1)

func _check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)

func _item(uid: int, type_id: String, suffix := "") -> Dictionary:
	return {"uid": uid, "type_id": type_id, "quality": "blue", "suffix": suffix, "is_relic": false}

func _identity(item: Dictionary) -> Array:
	return [item.type_id, item.quality, item.suffix, item.is_relic]

func _equip(bag: Array, owner: Dictionary, uid: int) -> bool:
	var item := Bag.take(bag, uid)
	if item.is_empty():
		return false
	if rules.equip(owner, item):
		return true
	bag.append(item)
	return false

func _ally(owner: Dictionary) -> UnitInstance:
	var unit := UnitInstance.new(UnitData.new(owner.id, "ally"))
	unit.equipment = owner.equipment.duplicate(true)
	return unit

func _scenario(game: Node, file_id: String) -> bool:
	var state := Services.run_state()
	state.army_roster = ["guardian", "guardian"]
	state.normalize_army()
	state.gold = 10
	state.next_item_uid = 6
	var spare := _item(1, "sword", "test_fire")
	var sword := _item(2, "sword", "test_fire")
	var amulet := _item(3, "test_amulet")
	var other := _item(4, "sword", "test_hp")
	var charm := _item(5, "test_amulet")
	state.backpack = [spare, other, sword, amulet, charm].duplicate(true)
	var groups := Bag.stacks(state.backpack, _identity, func(item): return item.uid)
	_check(groups == [[spare, sword], [amulet, charm], [other]], "Stack copies by demo fields")
	var first: Dictionary = state.army_roster[0]
	var second: Dictionary = state.army_roster[1]
	_check(_equip(state.backpack, first, 2), "Select second copy")
	_check(_equip(state.backpack, first, 3), "First amulet")
	_check(_equip(state.backpack, second, 4), "Second weapon")
	_check(_equip(state.backpack, second, 5), "Second amulet")
	_check(first.equipment == {"weapon": sword, "amulet": amulet}, "Selected UID in correct slot")
	_check(second.equipment == {"weapon": other, "amulet": charm}, "Second owner")
	_check(state.backpack == [spare], "Spare stays in bag")
	var roster: Array = state.army_roster.duplicate(true)
	game.save_progress()
	var reader := DemoArmySave.new(file_id, rules)
	state.army_roster = reader.load_army()
	state.backpack = reader.load_backpack()
	state.next_item_uid = reader.load_next_item_uid()
	_check(state.army_roster == roster and state.backpack == [spare], "JSON keeps slots, owners and spare")
	_check(state.next_item_uid == 6, "JSON restores UID counter")
	state.retries_left = 3
	state.store_wave_snapshot()
	state.add_gold(Bag.sell(state.backpack, state.army_roster, 2, PRICES))
	_check(state.gold == 10 and state.army_roster == roster and state.backpack == [spare], "Equipped sale blocked")
	var equipment: Dictionary = state.army_roster[0].equipment
	state.backpack.append(equipment.weapon)
	equipment.erase("weapon")
	state.add_gold(Bag.sell(state.backpack, state.army_roster, 2, PRICES))
	_check(state.gold == 17 and state.backpack == [spare] and equipment == {"amulet": amulet}, "One sale")
	_check(Bag.sell(state.backpack, state.army_roster, 2, PRICES) == 0 and state.backpack == [spare], "Already sold")
	state.next_item_uid += 1
	_check(state.retry_wave(), "Retry after sale")
	_check(state.gold == 10 and state.next_item_uid == 6, "Restore gold and UID counter")
	_check(state.army_roster == roster and state.backpack == [spare], "Restore sold copy to owner")

	var fallen := _ally(state.army_roster[0])
	var revived := _ally(state.army_roster[1])
	var allies := [fallen, revived]
	var enemy := UnitInstance.new(UnitData.new("armored", "enemy"))
	var battle := BattleSystem.new()
	battle.setup(allies, [enemy])
	revived.hp = 0
	var spell: Dictionary = BalanceData.get_data().spells.revive_1
	_check(battle.cast_spell(spell, Vector2.ZERO).success and revived.is_alive(), "Revive before victory")
	fallen.hp = 0
	enemy.hp = 0
	battle.step(0.05)
	_check(battle.finished and battle.victory, "Victory with one fallen ally")
	_check(Bag.recover_after_victory(state.backpack, allies) == [sword, amulet], "Recover both slots")
	state.army_roster = reader.snapshot(allies)
	_check(Bag.recover_after_victory(state.backpack, allies).is_empty(), "Repeat victory")
	_check(state.backpack == [spare, sword, amulet] and fallen.equipment.is_empty(), "One return per UID")
	_check(state.army_roster.size() == 1 and state.army_roster[0].equipment == roster[1].equipment, "Revived keeps both")
	_check(reader.valid_roster(state.army_roster, state.backpack, state.next_item_uid), "Unique ownership")
	_check(state.retry_wave() and state.army_roster == roster and state.backpack == [spare], "Restore after recovery")
	state.final_army = state.army_roster.duplicate(true)
	state.pending_loot = [6]
	state.loot_report = {"drops": [spare]}
	_check(state.can_retry_wave(), "Retry available before final defeat")
	Bag.discard_run_loot(state)
	for owner in state.army_roster + state.final_army:
		_check(owner.equipment.is_empty(), "Clear both slots")
	_check(state.backpack.is_empty() and state.pending_loot.is_empty() and state.loot_report.is_empty(), "Clear loot")
	_check(state.wave_snapshot.is_empty() and not state.retry_wave(), "Final defeat closes retry")
	return true

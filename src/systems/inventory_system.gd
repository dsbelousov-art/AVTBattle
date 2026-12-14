class_name InventorySystem
extends RefCounted

const SLOTS := ["weapon", "offhand", "armor", "amulet"]

func equip(unit_index: int, item_uid: int) -> Dictionary:
	var roster: Array = _state().army_roster
	if unit_index < 0 or unit_index >= roster.size():
		return _failure("Боец не найден")
	var backpack_index := _backpack_index(item_uid)
	if backpack_index < 0:
		return _failure("Предмет не найден в рюкзаке")
	var descriptor := _unit_descriptor(unit_index)
	var item := ItemInstance.new(_state().backpack[backpack_index])
	if not item.compatible_with(str(descriptor["id"])):
		return _failure("%s не может использовать этот предмет" % BalanceData.ally_data(str(descriptor["id"]))["name"])
	if item.slot().is_empty():
		return _failure("У предмета не указан слот")
	var before := _make_unit(descriptor)
	var previous: Variant = descriptor["equipment"].get(item.slot(), null)
	_state().backpack.remove_at(backpack_index)
	descriptor["equipment"][item.slot()] = item.to_dict()
	if previous is Dictionary:
		_state().backpack.append(previous)
	_update_hp(descriptor, before)
	return {"success": true, "message": "%s: %s экипирован" % [BalanceData.ally_data(str(descriptor["id"]))["name"], item.display_name()]}

func unequip(unit_index: int, slot_id: String) -> Dictionary:
	var roster: Array = _state().army_roster
	if unit_index < 0 or unit_index >= roster.size():
		return _failure("Боец не найден")
	var descriptor := _unit_descriptor(unit_index)
	var data: Variant = descriptor["equipment"].get(slot_id, null)
	if not data is Dictionary:
		return _failure("Слот уже пуст")
	var before := _make_unit(descriptor)
	var item := ItemInstance.new(data)
	descriptor["equipment"].erase(slot_id)
	_state().backpack.append(item.to_dict())
	_update_hp(descriptor, before)
	return {"success": true, "message": "%s снят и возвращён в рюкзак" % item.display_name()}

func sell(item_uid: int) -> Dictionary:
	var index := _backpack_index(item_uid)
	if index < 0:
		return _failure("Предмет не найден в рюкзаке")
	var item := ItemInstance.new(_state().backpack[index])
	var price := item.sale_price()
	_state().backpack.remove_at(index)
	_state().add_gold(price)
	return {"success": true, "message": "%s продан за %d золота" % [item.display_name(), price], "price": price}

func gray_sale() -> Dictionary:
	var count := 0
	var total := 0
	for data in _state().backpack:
		var item := ItemInstance.new(data)
		if item.quality == "gray":
			count += 1
			total += item.sale_price()
	return {"count": count, "total": total}

func sell_all_gray() -> Dictionary:
	var sale := gray_sale()
	if int(sale["count"]) == 0:
		return _failure("В рюкзаке нет серых вещей")
	_state().backpack = _state().backpack.filter(func(data: Dictionary) -> bool: return str(data.get("quality", "gray")) != "gray")
	_state().add_gold(int(sale["total"]))
	return {
		"success": true,
		"message": "Продано серых вещей: %d • +%d золота" % [int(sale["count"]), int(sale["total"])],
		"count": int(sale["count"]),
		"total": int(sale["total"])
	}

func auto_equip() -> int:
	var equipped := 0
	for unit_index in range(_state().army_roster.size()):
		var descriptor := _unit_descriptor(unit_index)
		for slot_id in SLOTS:
			var best_uid := -1
			var best_score := -1.0
			var current: Variant = descriptor["equipment"].get(slot_id, null)
			if current is Dictionary:
				best_score = ItemInstance.new(current).power_score()
			for data in _state().backpack:
				var item := ItemInstance.new(data)
				if item.slot() == slot_id and item.compatible_with(str(descriptor["id"])) and item.power_score() > best_score + 0.001:
					best_score = item.power_score()
					best_uid = item.uid
			if best_uid >= 0 and equip(unit_index, best_uid)["success"]:
				equipped += 1
	return equipped

func item_by_uid(item_uid: int) -> Dictionary:
	var index := _backpack_index(item_uid)
	return _state().backpack[index] if index >= 0 else {}

func equipped_item(unit_index: int, slot_id: String) -> Dictionary:
	if unit_index < 0 or unit_index >= _state().army_roster.size():
		return {}
	var descriptor := _unit_descriptor(unit_index)
	var data: Variant = descriptor["equipment"].get(slot_id, null)
	return data if data is Dictionary else {}

func _unit_descriptor(index: int) -> Dictionary:
	var descriptor: Variant = _state().army_roster[index]
	if descriptor is String:
		var unit_id: String = descriptor
		descriptor = {
			"id": unit_id,
			"hp": float(BalanceData.ally_data(unit_id)["hp"]),
			"level": int(_state().spawn_level_for(unit_id)),
			"experience": 0.0,
			"equipment": {}
		}
		_state().army_roster[index] = descriptor
	if not descriptor.has("equipment"):
		descriptor["equipment"] = {}
	return descriptor

func _make_unit(descriptor: Dictionary) -> UnitInstance:
	return SummonSystem.new().create_allies([descriptor])[0]

func _update_hp(descriptor: Dictionary, before: UnitInstance) -> void:
	var ratio := before.health_ratio()
	var after := _make_unit(descriptor)
	descriptor["hp"] = clampf(after.data.max_hp * ratio, 0.0, after.data.max_hp)

func _backpack_index(item_uid: int) -> int:
	for index in range(_state().backpack.size()):
		if int(_state().backpack[index].get("uid", 0)) == item_uid:
			return index
	return -1

func _failure(message: String) -> Dictionary:
	return {"success": false, "message": message}

func _state() -> Node:
	return Services.run_state()

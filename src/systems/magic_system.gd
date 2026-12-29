class_name MagicSystem
extends RefCounted

var offers: Array = []

func _init(generate: bool = true) -> void:
	if generate:
		generate_offers()

static func spell_data(spell_id: String) -> Dictionary:
	return BalanceData.get_data()["spells"].get(spell_id, {})

func generate_offers() -> void:
	offers.clear()
	var spells: Dictionary = BalanceData.get_data()["spells"]
	for category in ["passive", "instant", "target"]:
		var pool: Array = []
		for spell_id in spells:
			var upgrade := str(spells[spell_id].get("upgrade", ""))
			if not upgrade.is_empty() and Services.run_state().spell_upgrades.get(upgrade, 0) == 0:
				continue
			if str(spells[spell_id]["type"]) == category:
				pool.append(spell_id)
		var count := 2 if category == "passive" else 1
		for offer_index in range(count):
			var spell_id: String = pool[Services.rng().index(pool.size())]
			pool.erase(spell_id)
			offers.append({"spell": spell_id, "price": int(spells[spell_id]["price"]), "purchased": false})

func buy_offer(index: int) -> Dictionary:
	if index < 0 or index >= offers.size():
		return _failure("Предложение не найдено")
	var offer: Dictionary = offers[index]
	if offer["purchased"]:
		return _failure("Уже куплено")
	var state := Services.run_state()
	var hand_size: int = state.max_spell_hand()
	if state.spell_hand.size() >= hand_size:
		return _failure("Рука заполнена: максимум %d карт" % hand_size)
	var price := int(offer["price"])
	if state.gold < price:
		return _failure("Недостаточно золота")
	state.add_gold(-price)
	state.spell_hand.append({"uid": int(state.next_spell_uid), "id": offer["spell"], "used": false})
	state.next_spell_uid += 1
	offer["purchased"] = true
	Services.events().spells_changed.emit()
	var data := spell_data(offer["spell"])
	return {"success": true, "message": "%s добавлена в руку" % data["name"]}

func discard(index: int) -> Dictionary:
	var state := Services.run_state()
	if index < 0 or index >= state.spell_hand.size():
		return _failure("Карта не найдена")
	var entry: Dictionary = state.spell_hand[index]
	var data := spell_data(str(entry["id"]))
	state.spell_hand.remove_at(index)
	Services.events().spells_changed.emit()
	return {"success": true, "message": "%s сброшена без возврата золота" % data["name"]}

func apply_passives(battle: BattleSystem) -> void:
	for entry in Services.run_state().spell_hand:
		var data := spell_data(str(entry["id"]))
		if data.get("type", "") == "passive":
			battle.apply_passive(data)

func use_spell(index: int, battle: BattleSystem, target: Vector2 = Vector2.INF) -> Dictionary:
	var state := Services.run_state()
	if index < 0 or index >= state.spell_hand.size():
		return _failure("Карта не найдена")
	if battle == null or battle.finished:
		return _failure("Заклинания доступны только во время боя")
	var entry: Dictionary = state.spell_hand[index]
	if bool(entry.get("used", false)):
		return _failure("Карта уже использована в этой волне")
	var data := spell_data(str(entry["id"]))
	if data.get("type", "") == "passive":
		return _failure("Пассивная карта действует автоматически")
	if data.get("type", "") == "target" and not target.is_finite():
		return _failure("Перетащите карту на поле боя")
	var result: Dictionary = battle.cast_spell(data, target)
	if not result.get("success", false):
		return result
	entry["used"] = true
	Services.events().spells_changed.emit()
	return result

func finish_wave() -> void:
	var state := Services.run_state()
	var retained: Array = state.spell_hand.filter(func(entry: Dictionary) -> bool: return spell_data(str(entry["id"])).get("type", "") != "passive" and not bool(entry.get("used", false)))
	if retained.size() != state.spell_hand.size():
		state.spell_hand = retained
		Services.events().spells_changed.emit()

func _failure(message: String) -> Dictionary:
	return {"success": false, "message": message}

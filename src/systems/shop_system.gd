class_name ShopSystem
extends RefCounted

var offers: Array = []

func _init() -> void:
	generate_offers()

func generate_offers() -> void:
	offers.clear()
	var pool: Array = BalanceData.get_data()["shop"]["offer_pool"].duplicate()
	while offers.size() < int(BalanceData.get_data()["shop"]["offers"]):
		var pool_index: int = Services.rng().index(pool.size())
		var symbol_id: String = pool[pool_index]
		pool.remove_at(pool_index)
		offers.append({
			"symbol": symbol_id,
			"price": removal_or_symbol_price(symbol_id),
			"purchased": false
		})

func removal_or_symbol_price(symbol_id: String) -> int:
	return int(BalanceData.get_data()["shop"]["symbol_prices"][symbol_id])

func buy_offer(index: int) -> Dictionary:
	if index < 0 or index >= offers.size():
		return _failure("Предложение не найдено")
	var offer: Dictionary = offers[index]
	if offer["purchased"]:
		return _failure("Уже куплено")
	if _state().ribbon.size() >= int(BalanceData.get_data()["run"]["max_ribbon_size"]):
		return _failure("Лента заполнена: максимум %d символов" % int(BalanceData.get_data()["run"]["max_ribbon_size"]))
	var price := int(offer["price"])
	if _state().gold < price:
		return _failure("Недостаточно золота")
	_state().add_gold(-price)
	_state().ribbon.append(offer["symbol"])
	offer["purchased"] = true
	Services.events().ribbon_changed.emit()
	return {"success": true, "message": "%s добавлен в ленту" % BalanceData.symbol_data(offer["symbol"])["name"]}

func removal_cost() -> int:
	var shop: Dictionary = BalanceData.get_data()["shop"]
	return int(shop["remove_base"]) + int(shop["remove_step"]) * _state().removals

func remove_symbol(index: int) -> Dictionary:
	if _state().ribbon.size() <= int(BalanceData.get_data()["run"]["min_ribbon_size"]):
		return _failure("Минимальный размер ленты — %d символов" % int(BalanceData.get_data()["run"]["min_ribbon_size"]))
	if index < 0 or index >= _state().ribbon.size():
		return _failure("Сначала выберите символ")
	var cost := removal_cost()
	if _state().gold < cost:
		return _failure("Недостаточно золота")
	var removed: String = _state().ribbon[index]
	_state().add_gold(-cost)
	_state().ribbon.remove_at(index)
	_state().removals += 1
	Services.events().ribbon_changed.emit()
	return {"success": true, "message": "%s удалён; следующее удаление дороже" % BalanceData.symbol_data(removed)["name"]}

func refresh_offers() -> Dictionary:
	var cost := int(BalanceData.get_data()["shop"]["refresh_cost"])
	if _state().gold < cost:
		return _failure("Недостаточно золота")
	_state().add_gold(-cost)
	generate_offers()
	return {"success": true, "message": "Ассортимент обновлён"}

func _failure(message: String) -> Dictionary:
	return {"success": false, "message": message}

func _state() -> Node:
	return Services.run_state()

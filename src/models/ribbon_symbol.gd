class_name RibbonSymbol
extends RefCounted

var id: String
var display_name: String
var short: String
var effect: String
var amount: float = 0.0
var color: Color

func _init(symbol_id: String = "") -> void:
	if symbol_id.is_empty():
		return
	id = symbol_id
	var data := BalanceData.symbol_data(symbol_id)
	display_name = data["name"]
	short = data["short"]
	effect = data["effect"]
	amount = float(data.get("amount", 0.0))
	color = Color(data["color"])

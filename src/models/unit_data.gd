class_name UnitData
extends RefCounted

var id: String
var display_name: String
var role: String = ""
var side: String
var max_hp: float
var damage: float
var attacks_per_second: float
var attack_range: float
var speed: float
var heal_per_second: float = 0.0
var armor: float = 0.0
var color: Color
var short: String
var is_boss: bool = false
var texture_id: String = ""
var raw: Dictionary

func _init(unit_id: String = "", unit_side: String = "ally") -> void:
	if unit_id.is_empty():
		return
	id = unit_id
	side = unit_side
	raw = BalanceData.ally_data(unit_id).duplicate(true) if side == "ally" else BalanceData.enemy_data(unit_id).duplicate(true)
	display_name = raw["name"]
	role = raw.get("role", "")
	max_hp = float(raw["hp"])
	damage = float(raw["damage"])
	attacks_per_second = float(raw["attacks_per_second"])
	attack_range = float(raw["range"])
	speed = float(raw["speed"])
	heal_per_second = float(raw.get("heal_per_second", 0.0))
	armor = float(raw.get("armor", 0.0))
	color = Color(raw["color"])
	short = raw["short"]
	is_boss = bool(raw.get("boss", false))
	texture_id = raw.get("texture", id)

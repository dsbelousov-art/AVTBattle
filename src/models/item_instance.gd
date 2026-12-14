class_name ItemInstance
extends RefCounted

const NO_DAMAGE_TYPES := ["staff", "totem", "armor", "amulet"]
const SLOT_NAMES := {
	"weapon": "Оружие",
	"offhand": "Вторая рука",
	"armor": "Броня",
	"amulet": "Амулет"
}

var uid: int = 0
var type_id: String = ""
var quality: String = "gray"
var item_level: int = 1
var stats: Dictionary = {}
var sale_coefficient: float = 1.0
var source: String = ""
var special: String = ""

func _init(data: Dictionary = {}) -> void:
	uid = int(data.get("uid", 0))
	type_id = str(data.get("type_id", ""))
	quality = str(data.get("quality", "gray"))
	item_level = maxi(1, int(data.get("item_level", 1)))
	stats = data.get("stats", {}).duplicate(true)
	if type_id in NO_DAMAGE_TYPES:
		stats.erase("damage_pct")
	sale_coefficient = maxf(1.0, float(data.get("sale_coefficient", 1.0)))
	source = str(data.get("source", ""))
	special = str(data.get("special", ""))

func type_data() -> Dictionary:
	return BalanceData.get_data()["loot"]["item_types"].get(type_id, {})

func quality_data() -> Dictionary:
	return BalanceData.get_data()["loot"]["rarities"].get(quality, {})

func display_name() -> String:
	return str(type_data().get("name", "Неизвестный предмет"))

func quality_name() -> String:
	return str(quality_data().get("name", quality))

func color() -> Color:
	return Color(str(quality_data().get("color", "#a0a7b4")))

func slot() -> String:
	return str(type_data().get("slot", ""))

func slot_name() -> String:
	return str(SLOT_NAMES.get(slot(), slot()))

func allowed_class() -> String:
	return str(type_data().get("class", ""))

func compatible_with(unit_id: String) -> bool:
	return allowed_class().is_empty() or allowed_class() == unit_id

func is_legendary() -> bool:
	return quality == "orange"

func is_relic() -> bool:
	return source.begins_with("Реликвия")

func special_id() -> String:
	if int(quality_data().get("rank", 0)) < 3:
		return ""
	return special if not special.is_empty() else str(type_data().get("special", ""))

func special_data() -> Dictionary:
	return BalanceData.get_data()["loot"]["specials"].get(special_id(), {})

func special_description() -> String:
	return str(special_data().get("description", ""))

func sale_price() -> int:
	var loot: Dictionary = BalanceData.get_data()["loot"]
	var level_multiplier := 1.0 + float(loot["item_level_price_growth"]) * float(item_level - 1)
	return maxi(1, roundi(float(quality_data().get("price", 1.0)) * level_multiplier * sale_coefficient))

func stat_lines() -> Array:
	var lines: Array = []
	for stat_id in stats:
		var value := float(stats[stat_id])
		var definition: Dictionary = BalanceData.get_data()["loot"]["affixes"].get(stat_id, {})
		var title := str(definition.get("name", stat_id))
		if str(definition.get("kind", "percent")) == "coefficient":
			lines.append("%s +%.2f" % [title, value])
		else:
			lines.append("%s +%.1f%%" % [title, value * 100.0])
	return lines

func summary() -> String:
	var title := "%s  •  %s  •  Ур.%d" % [display_name(), quality_name(), item_level]
	if is_relic():
		title += "  •  РЕЛИКВИЯ"
	var lines := [title, "  •  ".join(stat_lines())]
	if not special_description().is_empty():
		lines.append("Особое: %s — %s" % [str(special_data().get("name", special_id())), special_description()])
	lines.append("Продажа: %d золота" % sale_price())
	return "\n".join(lines)

func power_score() -> float:
	var weights := {
		"damage_pct": 100.0,
		"hp_pct": 75.0,
		"attack_speed_pct": 90.0,
		"healing_pct": 100.0,
		"range_pct": 35.0,
		"speed_pct": 20.0,
		"armor": 220.0,
		"loot_quantity": 35.0,
		"loot_quality": 100.0,
		"sale_value": 20.0
	}
	var result := 0.0
	for stat_id in stats:
		result += float(stats[stat_id]) * float(weights.get(stat_id, 0.0))
	if not special_id().is_empty():
		result += 30.0 if is_relic() else 18.0
	return result

func to_dict() -> Dictionary:
	return {
		"uid": uid,
		"type_id": type_id,
		"quality": quality,
		"item_level": item_level,
		"stats": stats.duplicate(true),
		"sale_coefficient": sale_coefficient,
		"source": source,
		"special": special_id()
	}

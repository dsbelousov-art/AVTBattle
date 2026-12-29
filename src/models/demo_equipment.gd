class_name DemoEquipment
extends RefCounted

# Идентификаторы классов MVP. Таблицы суффиксов и амулетов передаёт вызывающий код.
const WEAPONS := {
	"guardian": ["sword", "mace", "axe"],
	"archer": ["bow", "heavy_bow", "dagger"],
	"healer": ["shaman_staff", "fire_staff", "ice_staff"],
	"lancer": ["scimitar", "pike", "lasso"]
}
const EFFECT_LEVEL := {"gray": 0, "green": 0, "blue": 1, "purple": 2, "orange": 3}
const ITEM_FIELDS := ["uid", "type_id", "quality", "suffix", "is_relic"]
const SLOTS := ["weapon", "amulet"]

var _suffixes: Dictionary
var _amulets: Dictionary

# type_id -> {suffix_id: "stat" | "special"}, amulet_id -> is_unique.
func _init(suffixes: Dictionary, amulets: Dictionary) -> void:
	_suffixes = suffixes.duplicate(true)
	_amulets = amulets.duplicate(true)

func slot(type_id: String) -> String:
	for weapons in WEAPONS.values():
		if type_id in weapons:
			return "weapon"
	return "amulet" if _amulets.has(type_id) else ""

func is_unique(type_id: String) -> bool:
	return _amulets.get(type_id, false) == true

func effect_level(item: Dictionary) -> int:
	if slot(item.type_id) != "weapon":
		return 0
	return EFFECT_LEVEL.get(item.quality, 0)

func valid_item(item: Dictionary) -> bool:
	# JSON возвращает числа как float. Принимаем только целые положительные UID.
	var uid: Variant = item.get("uid")
	if not (uid is int or uid is float) or not is_finite(uid) or uid <= 0 or uid != floor(uid):
		return false
	if not item.get("type_id") is String or not item.get("quality") is String:
		return false
	if not item.get("suffix") is String or not item.get("is_relic") is bool:
		return false
	if not EFFECT_LEVEL.has(item.quality) or (item.is_relic and item.quality != "orange"):
		return false
	# Уровень определяется редкостью, уникальность — каталогом.
	if item.size() != ITEM_FIELDS.size():
		return false
	match slot(item.type_id):
		"amulet":
			return item.suffix.is_empty()
		"weapon":
			if item.quality == "gray":
				return item.suffix.is_empty()
			var allowed: Dictionary = _suffixes.get(item.type_id, {})
			if item.suffix.is_empty() or allowed.size() < 3 or allowed.size() > 5:
				return false
			var kind: String = allowed.get(item.suffix, "")
			return kind == "stat" or (kind == "special" and effect_level(item) > 0)
	return false

func can_equip(unit_id: String, slot_id: String, item: Dictionary) -> bool:
	if not WEAPONS.has(unit_id) or not valid_item(item) or slot(item.type_id) != slot_id:
		return false
	return slot_id == "amulet" or item.type_id in WEAPONS[unit_id]

# Заполняет свободный слот постоянного бойца. Перемещением вещей занимается рюкзак.
func equip(fighter: Dictionary, item: Dictionary) -> bool:
	var equipment: Dictionary = fighter.get("equipment", {})
	if not item.get("type_id") is String or equipment.size() >= SLOTS.size():
		return false
	var slot_id := slot(item.type_id)
	if equipment.has(slot_id) or not can_equip(fighter.get("id", ""), slot_id, item):
		return false
	equipment[slot_id] = item.duplicate(true)
	fighter["equipment"] = equipment
	return true

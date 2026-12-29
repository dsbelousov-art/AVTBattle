class_name DemoArmySave
extends ArmySaveSystem

# Отдельный файл для проверки ДЕМО до решения о профилях MVP в AVT-34.
var _rules: DemoEquipment

func _init(file_id: String, rules: DemoEquipment) -> void:
	save_path = "user://demo_%s.json" % file_id.validate_filename()
	_rules = rules

func _valid_items(source: Variant) -> Array:
	var result := super._valid_items(source)
	for item in result:
		item.uid = int(item.uid)
	return result

func _is_valid_item(data: Dictionary) -> bool:
	return _rules.valid_item(data)

func _valid_equipment(source: Variant, unit_id: String) -> Dictionary:
	var result: Dictionary = {}
	if source is Dictionary:
		for slot_id in DemoEquipment.SLOTS:
			var item: Variant = source.get(slot_id)
			if item is Dictionary and _rules.can_equip(unit_id, slot_id, item):
				result[slot_id] = item.duplicate(true)
				result[slot_id].uid = int(item.uid)
	return result

# Отказ до записи сохраняет предыдущий состав целиком.
func valid_roster(army: Array, backpack: Array, next_item_uid: int) -> bool:
	var seen := {}
	var items := backpack.duplicate()
	for fighter in army:
		if not fighter is Dictionary or not DemoEquipment.WEAPONS.has(fighter.get("id")):
			return false
		var equipment: Variant = fighter.get("equipment", {})
		if not equipment is Dictionary:
			return false
		var valid := _valid_equipment(equipment, fighter.id)
		if valid.size() != equipment.size():
			return false
		items.append_array(valid.values())
	for item in items:
		if not item is Dictionary or not _is_valid_item(item):
			return false
		var uid := int(item.uid)
		if seen.has(uid) or uid >= next_item_uid:
			return false
		seen[uid] = true
	return next_item_uid > 0

func save_roster(army: Array, run_number: int, backpack: Array, next_item_uid: int, legendary_pity: int) -> void:
	if not valid_roster(army, backpack, next_item_uid):
		push_warning("ДЕМО: запись отклонена, проверьте экипировку и UID")
		return
	super.save_roster(army, run_number, backpack, next_item_uid, legendary_pity)

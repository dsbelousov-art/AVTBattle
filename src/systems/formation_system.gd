class_name FormationSystem
extends RefCounted

func apply_allies(units: Array, layout: String = "zones") -> void:
	apply(units, layout, false)

func apply_enemies(units: Array, layout: String = "zones") -> void:
	apply(units, layout, true)

func apply(units: Array, layout: String, enemies: bool) -> void:
	match layout:
		"two_sides":
			_two_sides(units)
		"circle":
			_circle(units)
		_:
			_zones(units, enemies)

func _zones(units: Array, enemies: bool) -> void:
	var data: Dictionary = BalanceData.get_data()["formation"]
	var frontline_x := float(data["enemy_frontline_x"] if enemies else data["frontline_x"])
	var backline_x := float(data["enemy_backline_x"] if enemies else data["backline_x"])
	var frontline_direction := -1.0 if enemies else 1.0
	var backline_direction := 1.0 if enemies else -1.0
	_zones_at(units, frontline_x, backline_x, frontline_direction, backline_direction)

func _zones_at(units: Array, frontline_x: float, backline_x: float, frontline_direction: float, backline_direction: float = 0.0) -> void:
	var groups := _groups(units)
	_place_zone(groups["melee"], frontline_x, frontline_direction)
	_place_zone(_interleave(groups["ranged"], groups["healers"]), backline_x, frontline_direction if is_zero_approx(backline_direction) else backline_direction)

func _place_zone(units: Array, center_x: float, direction: float) -> void:
	if units.is_empty():
		return
	var data: Dictionary = BalanceData.get_data()["formation"]
	var top := float(data["zone_vertical_margin"])
	var bottom := float(BalanceData.get_data()["battle"]["field_height"]) - top
	var width := float(data["zone_half_width"])
	for index in range(units.size()):
		var fraction := 0.5 if units.size() == 1 else float(index) / float(units.size() - 1)
		var offset := sin(float(index) * 2.399963) * width * direction
		units[index].position = Vector2(center_x + offset, lerpf(top, bottom, fraction))

func place_new_allies(existing: Array, new_units: Array) -> void:
	var placed: Array = []
	for unit in new_units:
		var frontline: bool = unit.data.attack_range < 100.0 and not unit.data.raw.has("heal_per_second")
		var data: Dictionary = BalanceData.get_data()["formation"]
		var center_x := float(data["frontline_x"] if frontline else data["backline_x"])
		var direction := 1.0 if frontline else -1.0
		var occupied := existing.filter(func(other: UnitInstance) -> bool: return (other.data.attack_range < 100.0 and not other.data.raw.has("heal_per_second")) == frontline)
		occupied.append_array(placed.filter(func(other: UnitInstance) -> bool: return (other.data.attack_range < 100.0 and not other.data.raw.has("heal_per_second")) == frontline))
		unit.position = _free_zone_position(occupied, center_x, direction, data)
		placed.append(unit)

func _free_zone_position(occupied: Array, center_x: float, direction: float, data: Dictionary) -> Vector2:
	var top := float(data["zone_vertical_margin"])
	var bottom := float(BalanceData.get_data()["battle"]["field_height"]) - top
	var step := 22.0
	var minimum_distance := 34.0
	var best := Vector2(center_x, (top + bottom) * 0.5)
	var best_distance := -1.0
	for y in range(int(top), int(bottom) + 1, int(step)):
		var position := Vector2(_zone_x(center_x, occupied.size(), direction, data), float(y))
		var distance := _nearest_distance(position, occupied)
		if distance >= minimum_distance:
			return position
		if distance > best_distance:
			best_distance = distance
			best = position
	if bottom + step <= float(BalanceData.get_data()["battle"]["field_height"]) - 30.0:
		return Vector2(_zone_x(center_x, occupied.size(), direction, data), bottom + step)
	if top - step >= 20.0:
		return Vector2(_zone_x(center_x, occupied.size(), direction, data), top - step)
	return best

func _zone_x(center_x: float, index: int, direction: float, data: Dictionary) -> float:
	return center_x + sin(float(index) * 2.399963) * float(data["zone_half_width"]) * direction

func _nearest_distance(position: Vector2, occupied: Array) -> float:
	if occupied.is_empty():
		return 1000.0
	var result := 1000.0
	for other in occupied:
		result = minf(result, position.distance_to(other.position))
	return result

func _two_sides(units: Array) -> void:
	var left: Array = []
	var right: Array = []
	for index in range(units.size()):
		if index % 2 == 0:
			left.append(units[index])
		else:
			right.append(units[index])
	_zones_at(left, 330.0, 210.0, -1.0)
	_zones_at(right, 570.0, 710.0, 1.0)

func _circle(units: Array) -> void:
	var data: Dictionary = BalanceData.get_data()["formation"]
	var groups := _groups(units)
	_place_circle(groups["melee"], float(data["circle_outer_radius_x"]), float(data["circle_outer_radius_y"]), data)
	_place_circle(_interleave(groups["ranged"], groups["healers"]), float(data["circle_inner_radius_x"]), float(data["circle_inner_radius_y"]), data)

func _place_circle(units: Array, radius_x: float, radius_y: float, data: Dictionary) -> void:
	var center := Vector2(float(data["circle_center_x"]), float(data["circle_center_y"]))
	for index in range(units.size()):
		var angle := TAU * float(index) / float(maxi(1, units.size()))
		units[index].position = center + Vector2(cos(angle) * radius_x, sin(angle) * radius_y)

func _groups(units: Array) -> Dictionary:
	var groups := {"melee": [], "ranged": [], "healers": []}
	for unit in units:
		if unit.data.raw.has("heal_per_second"):
			groups["healers"].append(unit)
		elif unit.data.attack_range < 100.0:
			groups["melee"].append(unit)
		else:
			groups["ranged"].append(unit)
	return groups

func _interleave(ranged: Array, healers: Array) -> Array:
	var result := ranged.duplicate()
	for healer_index in range(healers.size()):
		var insert_index := floori(float(healer_index + 1) * ranged.size() / float(healers.size() + 1)) + healer_index
		result.insert(clampi(insert_index, 0, result.size()), healers[healer_index])
	return result

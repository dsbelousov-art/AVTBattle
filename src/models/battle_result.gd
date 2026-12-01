class_name BattleResult
extends RefCounted

var victory: bool = false
var duration: float = 0.0
var log: Array = []
var surviving_allies: int = 0
var remaining_enemies: int = 0
var reason: String = ""

func to_dict() -> Dictionary:
	return {
		"victory": victory,
		"duration": duration,
		"surviving_allies": surviving_allies,
		"remaining_enemies": remaining_enemies,
		"reason": reason
	}

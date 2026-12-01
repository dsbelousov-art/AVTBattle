class_name SpinResult
extends RefCounted

var grid: Array = []
var winning_lines: Array = []

func _init(spin_grid: Array = [], lines: Array = []) -> void:
	grid = spin_grid
	winning_lines = lines

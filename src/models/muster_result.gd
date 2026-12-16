class_name MusterResult
extends RefCounted

var grid: Array = []
var winning_lines: Array = []

func _init(muster_grid: Array = [], lines: Array = []) -> void:
	grid = muster_grid
	winning_lines = lines

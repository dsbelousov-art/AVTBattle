class_name RibbonSystem
extends RefCounted

const LINES := [
	[0, 1, 2],
	[3, 4, 5],
	[6, 7, 8],
	[0, 4, 8],
	[2, 4, 6],
	[0, 3, 6],
	[1, 4, 7],
	[2, 5, 8]
]

func muster(strip: Array) -> MusterResult:
	assert(not strip.is_empty(), "Cannot muster an empty ribbon")
	var grid: Array = []
	for cell in range(9):
		grid.append(strip[Services.rng().index(strip.size())])
	return MusterResult.new(grid, evaluate(grid))

func muster_column(grid: Array, column: int, strip: Array) -> MusterResult:
	assert(grid.size() == 9 and column >= 0 and column < 3 and not strip.is_empty())
	var redrawn := grid.duplicate()
	for row in range(3):
		var index := column + row * 3
		redrawn[index] = strip[Services.rng().index(strip.size())]
	return MusterResult.new(redrawn, evaluate(redrawn))

func evaluate(grid: Array) -> Array:
	assert(grid.size() == 9)
	var wins: Array = []
	for line_index in range(LINES.size()):
		var cells: Array = LINES[line_index]
		var symbol_id: String = grid[cells[0]]
		if symbol_id == "empty":
			continue
		if grid[cells[1]] == symbol_id and grid[cells[2]] == symbol_id:
			var symbol := RibbonSymbol.new(symbol_id)
			wins.append({
				"line": line_index,
				"cells": cells.duplicate(),
				"symbol": symbol_id,
				"effect": symbol.effect,
				"amount": symbol.amount
			})
	return wins

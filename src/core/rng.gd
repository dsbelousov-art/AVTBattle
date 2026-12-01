extends Node

var _random := RandomNumberGenerator.new()
var current_seed: int = 0

func _ready() -> void:
	start_run()

func start_run(value: int = 0) -> int:
	if value == 0:
		_random.randomize()
	else:
		_random.seed = value
	current_seed = int(_random.seed)
	return current_seed

func randi_range(from_value: int, to_value: int) -> int:
	return _random.randi_range(from_value, to_value)

func randf() -> float:
	return _random.randf()

func index(size: int) -> int:
	assert(size > 0)
	return _random.randi_range(0, size - 1)

func pick(values: Array) -> Variant:
	return values[index(values.size())]

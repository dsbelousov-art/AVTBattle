class_name Services
extends RefCounted

static func rng() -> Node:
	return Engine.get_main_loop().root.get_node("RNG")

static func run_state() -> Node:
	return Engine.get_main_loop().root.get_node("RunState")

static func events() -> Node:
	return Engine.get_main_loop().root.get_node("EventBus")

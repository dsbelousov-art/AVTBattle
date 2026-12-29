# Run at 20 fps. Set AVT_PREVIEW_DIR to an existing directory for PNG capture.
extends SceneTree

func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(850, 370)
	var field := preload("res://src/ui/battle_field.gd").new()
	field.size = Vector2(900, 340)
	root.add_child(field)
	root.canvas_transform = Transform2D(0.0, Vector2(425, 218)).scaled_local(Vector2(3,3)).translated_local(Vector2(-274,-170))
	var healer := UnitInstance.new(UnitData.new("healer", "ally"), Vector2(193,170))
	var warrior := UnitInstance.new(UnitData.new("guardian", "ally"), Vector2(339,170))
	var battle := BattleSystem.new()
	battle.setup([healer, warrior], [])
	field.set_units(battle.allies, [])
	warrior.hp = warrior.data.max_hp * .35
	var output := OS.get_environment("AVT_PREVIEW_DIR")
	for tick in 60:
		if tick in [5, 25, 45]:
			healer.cooldown = 0
			var cast := battle._try_heal(healer)
			assert(cast)
			for event in battle.drain_events():
				field.handle_event(event)
			assert(field._traces.is_empty())
			assert(field._views[warrior.uid]._heal_remaining > 0)
			assert(field._views[healer.uid]._heal_remaining == 0)
		if tick >= 25 and tick < 37:
			warrior.position.x += 3
		await process_frame
		if not output.is_empty():
			RenderingServer.force_draw()
			var result := root.get_texture().get_image().save_png(output.path_join(str(tick)+".png"))
			assert(result == OK)
	healer._special_ids["healing_ring"] = true
	warrior.position.x = healer.position.x + 25
	battle._process_ally_special(healer)
	for event in battle.drain_events():
		field.handle_event(event)
	assert(field._views[healer.uid]._heal_remaining > 0 and field._views[warrior.uid]._heal_remaining > 0)
	assert(field._traces.is_empty())
	healer.cooldown = 0
	battle._try_attack(healer, warrior)
	for event in battle.drain_events():
		field.handle_event(event)
	assert(field._traces.size() == 1 and field._traces[0].has("magic"))
	print("Healing on recipients and offensive projectile OK")
	quit()

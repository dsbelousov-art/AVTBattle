# Run at --fixed-fps 20. Both rows use the normal attack event and battle view.
extends SceneTree

func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(900, 520)
	var field := preload("res://src/ui/battle_field.gd").new()
	field.size = Vector2(900,340)
	root.add_child(field)
	var archers := []
	var targets := []
	for i in range(2):
		var y := 100 + i * 142
		var shooter := UnitInstance.new(UnitData.new("enemy_archer", "enemy"), Vector2(572 if i == 0 else 328, y))
		var target := UnitInstance.new(UnitData.new("swarmer", "enemy"), Vector2(328 if i == 0 else 572, y))
		target.side = "ally"
		target.data.max_hp = 1000.0
		target.hp = 1000.0
		target.face_point(shooter.position)
		shooter.face_point(target.position)
		shooter.data.attacks_per_second = 1.0 + i
		archers.append(shooter)
		targets.append(target)
	field.set_units(targets,archers)
	root.canvas_transform = Transform2D(0.0, Vector2(450,260)).scaled_local(Vector2(1.8,1.8)).translated_local(Vector2(-450,-170))
	var dir := OS.get_environment("AVT_PREVIEW_DIR")
	var battle := BattleSystem.new()
	battle.setup(targets,archers)
	for tick in range(80):
		for i in range(2):
			var unit: UnitInstance = archers[i]
			if tick % (20 >> i) == 0:
				unit.cooldown = 0.0
				battle._try_attack(unit,targets[i])
				for event in battle.drain_events():
					field.handle_event(event)
				var view = field._views[unit.uid]
				var sprite: AnimatedSprite2D = view._sprite
				var trace: Dictionary = field._traces.back()
				assert(is_equal_approx(trace.from.y, trace.to.y))
				var tip: Vector2 = Vector2(-380 if i == 0 else 380, -408) * view._sprite_scale
				assert(trace.from.is_equal_approx(view.transform * (tip + Vector2(0,30))))
				assert(sprite.frame == 0 and sprite.animation == "attack_01")
				assert(is_equal_approx(sprite.get_playing_speed() * 12.0, 9.0 / unit.cooldown))
		if dir.is_empty():
			await process_frame
		else:
			await RenderingServer.frame_post_draw
			var result := root.get_texture().get_image().save_png(dir.path_join(str(tick) + ".png"))
			assert(result == OK)
	field.battle_time_scale = 0.25
	for unit in archers:
		var view = field._views[unit.uid]
		view.flash_attack()
		assert(is_equal_approx(view._sprite.get_playing_speed() * 12.0, 0.25 * 9.0 / unit.cooldown))
	print("Shot origin, mirror and cadence OK")
	quit()

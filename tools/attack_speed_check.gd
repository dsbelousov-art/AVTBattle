extends SceneTree

func _initialize() -> void:
	call_deferred("_check")

func _check() -> void:
	var total := 0
	var battle := BattleSystem.new()
	battle.setup([], [])
	for side in ["ally","enemy"]:
		var roster: Dictionary = BalanceData.get_data()["allies" if side == "ally" else "enemies"]
		for id in roster:
			var model := UnitInstance.new(UnitData.new(id,side),Vector2.ZERO)
			var view := preload("res://src/ui/unit_view.gd").new()
			root.add_child(view)
			view.setup(model,Vector2.ZERO)
			assert(view._sprite != null, id)
			for haste in [0.0, 3.0]:
				model.haste_remaining = haste
				model.cooldown = 1.0 / battle._attack_rate(model)
				view.flash_attack()
				var sprite: AnimatedSprite2D = view._sprite
				var frames := sprite.sprite_frames
				var action := sprite.animation
				var length := 0.0
				for i in frames.get_frame_count(action):
					length += frames.get_frame_duration(action,i)
				for speed in [1.0, 0.25, 2.0]:
					view.battle_time_scale = speed
					var actual := length / (frames.get_animation_speed(action) * sprite.get_playing_speed())
					assert(is_equal_approx(actual,model.cooldown/speed),id)
				total += 1
			view.play_death()
			assert(view._sprite.speed_scale == 1.0)
			view.queue_free()
	print("Timed animation checks passed: ",total)
	quit()

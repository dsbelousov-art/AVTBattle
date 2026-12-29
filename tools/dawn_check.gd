extends SceneTree

func _initialize() -> void:
	call_deferred("_check")

func _check() -> void:
	var editor := UnitEditor.new()
	root.add_child(editor)
	var found_priest := false
	for button in editor.find_children("*", "Button", true, false):
		if button is UnitArtButton and button.unit_id == "priest_light":
			assert(button._image.texture != null and button.section == "enemies")
			found_priest = true
	assert(found_priest)
	editor.queue_free()
	print("Priest editor portrait OK")
	var field := preload("res://src/ui/battle_field.gd").new()
	root.add_child(field)
	var seen := {}
	for wave in range(1,16):
		var expected: Dictionary = BalanceData.wave_data(wave)["enemies"]
		var actual := {}
		var enemies := WaveSystem.new().create_enemies(wave)
		field.set_units([], enemies)
		for unit in enemies:
			var id: String = unit.data.id
			var profile := UnitAnimation.profile_for(unit)
			if profile in UnitAnimation.HD_SHEETS:
				var live_view = field._views[unit.uid]
				assert(live_view._skin.is_empty() and live_view._profile == profile)
				var idle = live_view._sprite.sprite_frames.get_frame_texture("idle", 0)
				assert(idle.atlas.resource_path == "res://assets/tiny_rpg/%s/idle.png" % UnitAnimation.HD_SHEETS[profile])
				if not seen.has(id):
					seen[id] = wave
			assert(id != "priest_light")
			actual[id] = actual.get(id,0) + 1
		assert(actual.size() == expected.size())
		for id in expected:
			assert(actual.get(id,0) == int(expected[id]))
	field.queue_free()
	assert(seen.has("enemy_archer") and seen.has("swarmer") and seen.has("armored") and seen.has("berserker"))
	print("15 waves OK. First appearances in BattleField: ", seen)
	var battle := BattleSystem.new()
	battle._zones.append({"kind":"wall", "position":Vector2(300,300), "width":40, "height":200})
	var views := []
	for id in UnitAnimation.DAWN_TEXTURES:
		var model := UnitInstance.new(UnitData.new(id,"enemy"),Vector2(420,300))
		var view = load("res://src/ui/unit_view.gd").new()
		root.add_child(view)
		view.setup(model,model.position)
		assert(view._profile == "dawn_" + id)
		views.append(view)
		for step in range(60):
			battle._move_unit(model,Vector2(50,300),2)
			view.target_position = model.position
			view._process(1.0/60)
		assert(view._sprite.animation == "walk")
		# Hold at the wall after contact. Normal movement slides along the edge.
		assert(model.position.x >= 320 and model.position.y < 300)
		var stop := model.position
		for step in range(90):
			model.position = stop + Vector2(step%2,0)
			view._process(1.0/60)
			if step > 20:
				assert(view._sprite.animation == "idle")
		print(id, " walk / stop OK")
	for action in ["attack","hurt","block","aoe","summon","enrage","death"]:
		for view in views:
			var sprite = view._sprite
			if action == "hurt":
				view.flash_hit()
			elif action == "death":
				view.unit.hp = 0
				view.play_death()
			elif action == "block":
				if not sprite.sprite_frames.has_animation("block"):
					continue
				view.flash_block()
			else:
				if action == "aoe" and not view.unit.data.is_boss:
					continue
				if action in ["summon","enrage"] and view.unit.data.id not in ["berserker","orc_king"]:
					continue
				view.flash_attack(action)
			assert(sprite.animation == ("attack_01" if action=="attack" else action))
			assert(sprite.sprite_frames.get_frame_count(sprite.animation) >= 4)
		var wait_time := 1.15
		if action == "attack":
			for view in views:
				wait_time = maxf(wait_time, 0.1 + 1.0 / view.unit.data.attacks_per_second)
		await create_timer(wait_time).timeout
		for view in views:
			assert(view._death_finished if action=="death" else view._sprite.animation=="idle")
		print(action," OK")
	quit()

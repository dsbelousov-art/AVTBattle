extends SceneTree

func _initialize() -> void:
	call_deferred("_check")

func _check() -> void:
	_check_behaviour()
	var total := 0
	for profile in UnitAnimation.HD_SHEETS:
		var frames := UnitAnimation._frames_for(profile)
		for action in ["idle","walk","attack_01","hurt","death"]:
			if action == "attack_01" and profile == "wraith":
				assert(not frames.has_animation(action))
				continue
			assert(frames.has_animation(action), profile + "/" + action)
		for action in frames.get_animation_names():
			if action == "default":
				continue
			var count := frames.get_frame_count(action)
			assert(count == (32 if profile=="dawn_runner" and action=="walk" else 16 if action == "walk" else 6 if action == "hurt" else 9),profile + "/" + action)
			total += count
		if profile in ["raised_guard", "raised_bow", "abyss_demon", "wraith"]:
			var actor := preload("res://src/ui/unit_view.gd").new()
			var model := UnitInstance.summoned(profile, Vector2.ZERO)
			root.add_child(actor)
			actor.setup(model,Vector2.ZERO)
			assert(actor._profile == profile)
			if profile in ["raised_guard", "raised_bow"]:
				assert(frames.get_frame_count("rise") == 9)
				for step in 9:
					model.rise_remaining = UnitInstance.RISE_TIME * (1.0 - (step + 0.1) / 9.0)
					actor._process(1.0 / 15)
					assert(actor._sprite.animation == "rise" and actor._sprite.frame == step)
				model.rise_remaining = 0.0
				actor._process(1.0 / 15)
				assert(actor._sprite.animation == "idle")
			for kind in ["attack", "enrage", "aoe", "summon"]:
				if (kind == "attack" and profile != "wraith") or frames.has_animation(kind):
					actor.flash_attack(kind)
					assert(actor._sprite.animation == ("attack_01" if kind == "attack" else kind))
			actor.free()
		UnitAnimation._cache.clear()
		await process_frame
	print("HD profiles ", UnitAnimation.HD_SHEETS.size(), ", frames ",total)
	quit()

func _check_behaviour() -> void:
	var battle := BattleSystem.new()
	var demon := UnitInstance.summoned("abyss_demon", Vector2(250,160))
	var hound := UnitInstance.new(UnitData.new("runner", "enemy"), Vector2(550,160))
	battle.setup([demon], [hound])
	battle.step(0.1)
	assert(battle.fire_trail.size() == 1)
	hound.position = Vector2(254,160)
	battle.fire_trail.append(battle.fire_trail[0].duplicate())
	var hp := hound.hp
	battle._tick_fire(2.9)
	assert(not battle.fire_trail.is_empty())
	battle._tick_fire(0.2)
	assert(battle.fire_trail.is_empty())
	assert(is_equal_approx(hp - hound.hp, BattleSystem.TRAIL_DPS * 3))
	assert(demon.hp == demon.data.max_hp)
	var view := preload("res://src/ui/unit_view.gd").new()
	root.add_child(view)
	view.setup(hound, hound.position)
	var frames := {}
	for i in 45:
		hound.position.x -= 2
		view.target_position = hound.position
		view._process(1.0/60)
		if i >= 5:
			view.flash_hit()
			assert(view._sprite.animation == "walk")
			frames[view._sprite.frame] = true
	assert(frames.size() >= 24)
	view.free()

	var priest := UnitInstance.new(UnitData.new("priest_light", "enemy"), Vector2(500,160))
	var guard := UnitInstance.new(UnitData.new("armored", "enemy"), Vector2(400,160))
	battle.setup([demon], [priest,guard])
	# Keep the patient safe until the next cast.
	demon.stun_remaining = 1.0
	guard.hp -= 4
	battle.step(0.05)
	assert(guard.hp < guard.data.max_hp and priest.heals_made == 0)
	assert(priest.attacks_made == 1 and demon.hp < demon.data.max_hp)
	demon.position.x = 100
	assert(UnitAnimation.attack_for(priest, false, "heal") == "heal")
	for i in 13:
		battle.step(0.05)
	assert(guard.hp == guard.data.max_hp and priest.heals_made == 1)
	var ghost := UnitInstance.summoned("wraith", Vector2(320,160))
	guard.position = Vector2(700,160)
	var fallen := UnitInstance.new(UnitData.new("runner", "enemy"), Vector2(395,160))
	var archer := UnitInstance.new(UnitData.new("archer", "ally"), Vector2(335,100))
	battle.setup([ghost, archer], [guard, fallen])
	battle.step(0.01)
	assert(ghost.summons_made == 0)
	fallen.hp = 0
	battle.step(1.0/60)
	archer.hp = 0
	var skeleton: UnitInstance = battle.allies[2]
	var start := skeleton.position
	for i in 199:
		battle.step(1.0/60)
		if i < 35:
			assert(skeleton.position == start and skeleton.attacks_made == 0)
	assert(skeleton.rise_remaining == 0 and skeleton.position != start)
	assert(ghost.attacks_made == 0 and ghost.summons_made == 2)
	assert(battle.allies[2].summon_kind == "raised_guard" and battle.allies[3].summon_kind == "raised_bow")
	print("Trail damage, expiry, run while hit, healing, light and summoning OK")

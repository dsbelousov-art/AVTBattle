extends SceneTree

class Actor extends "res://src/ui/unit_view.gd":
	func _draw() -> void:
		draw_set_transform(Vector2(0, 30), 0.0, Vector2(1, .2))
		draw_circle(Vector2.ZERO, 29 if _profile == "chaos_rider" else 19, Color(0,0,0,.4))

func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1280, 648)
	RenderingServer.set_default_clear_color(Color("#28142f"))
	var actors := []
	var roles := ["warrior", "bow", "iron", "rider", "shaman", "fire", "ice"]
	var titles := ["Воин", "Лучник", "Бронированный воин", "Наездник", "Шаман", "Маг огня", "Маг льда"]
	var dir := OS.get_environment("AVT_PREVIEW_DIR")
	for i in range(7):
		var x := 158 + (i % 4) * 320 if i < 4 else 254 + (i-4) * 386
		var y := 190 if i < 4 else 476
		var id: String = ["guardian", "archer", "guardian", "lancer", "healer", "healer", "healer"][i]
		var model := UnitInstance.new(UnitData.new(id, "ally"), Vector2(x - 40, y))
		if i == 2:
			model.level = 3
		if i > 4:
			model.equipment["weapon"] = {"type_id": roles[i] + "_staff"}
		var view := Actor.new()
		root.add_child(view)
		view.setup(model, model.position)
		view.scale = Vector2.ONE * 2.45
		view.set_process(false)
		assert(view._profile == "chaos_" + roles[i])
		actors.append(view)
		var label := Label.new()
		label.text = titles[i]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.position = Vector2(x - 150, y + 97)
		label.size.x = 300
		label.add_theme_font_size_override("font_size", 19)
		label.modulate = Color("efce9e")
		root.add_child(label)
	for tick in range(160):
		for view in actors:
			var travel := 5 if tick >= 10 and tick < 36 else (-5 if tick >= 45 and tick < 63 else 0)
			var phase: float = view._stride_phase
			view.unit.position.x += travel
			view.target_position = view.unit.position
			if tick in [72, 96]:
				view.unit.cooldown = 1.15 if tick == 72 else 0.65
				view.flash_attack("heal" if tick == 96 and view.unit.data.id == "healer" else "attack")
			if tick == 111:
				view.flash_block()
			if tick == 131:
				view.unit.hp = 0
				view.play_death()
			view._process(.05)
			assert(view._sprite.flip_h)
			if tick in [43, 71]:
				assert(view._sprite.animation == "idle")
			if tick in [20, 54]:
				assert(view._sprite.animation == "walk")
				assert(wrapf(view._stride_phase - phase, -.5, .5) * travel > 0)
			if tick in [72, 96]:
				var clip: String = view._sprite.animation
				var frames: SpriteFrames = view._sprite.sprite_frames
				var duration: float = frames.get_frame_count(clip)/(frames.get_animation_speed(clip)*view._sprite.get_playing_speed())
				assert(is_equal_approx(duration, view.unit.cooldown))
		if not dir.is_empty():
			await process_frame
			RenderingServer.force_draw()
			var result := root.get_texture().get_image().save_png(dir.path_join(str(tick)+".png"))
			assert(result == OK)
		else:
			await process_frame
	print("Seven orcs OK")
	quit()

# Presentation-only rehearsal. No changes to target selection or battle positions.
extends SceneTree

func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(850, 300)
	RenderingServer.set_default_clear_color(Color("#2b1434"))
	var dir := OS.get_environment("AVT_PREVIEW_DIR")
	var actors := []
	for id in ["swarmer", "enemy_archer", "runner", "archer"]:
		var ally: bool = id == "swarmer" or id == "archer"
		var model := UnitInstance.new(UnitData.new(id, "ally" if id == "archer" else "enemy"), Vector2(151 if ally else 699, 158))
		if ally:
			model.side = "ally"
			model.attack_direction = 0
		var view = load("res://src/ui/unit_view.gd").new()
		root.add_child(view)
		view.setup(model, model.position)
		view.scale = Vector2.ONE * 2.45
		view.visible = id in ["swarmer", "enemy_archer"]
		view.set_process(false)
		actors.append(view)
	for tick in range(100):
		var travel := 5 if tick >= 6 and tick < 38 else (-5 if tick >= 54 and tick < 86 else 0)
		for view in actors:
			var left: bool = view.unit.side == "enemy"
			var hd: bool = view._profile in UnitAnimation.HD_SHEETS
			var old_phase: float = view._stride_phase
			view.unit.position.x += -travel if left else travel
			view.target_position = view.unit.position
			view._process(.05)
			assert(view._sprite.flip_h == (not left if hd else left))
			if tick in [20, 70]:
				assert(view._sprite.animation == "walk")
				var speed: float = wrapf(view._stride_phase - old_phase, -.5, .5) if hd else view._sprite.get_playing_speed()
				assert(speed * travel > 0)
			if tick in [50, 98]:
				assert(view._sprite.animation == "idle")
		if not dir.is_empty():
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(dir.path_join(str(tick) + ".png")) == OK)
	print("Advance, retreat and stop OK for both sides, HD and regular")
	quit()

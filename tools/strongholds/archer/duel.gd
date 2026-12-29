# Capture a deterministic sparring session without the temporary commander skins.
extends SceneTree

class PreviewField extends "res://src/ui/battle_field.gd":
	func _battle_skin(unit: UnitInstance) -> String:
		return "dawn_berserker" if unit.data.id == "berserker" else ""

func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	seed(4242)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(900, 340)
	var field := PreviewField.new()
	field.size = root.size
	root.add_child(field)
	var battle := BattleSystem.new()
	var commander := UnitInstance.new(UnitData.new("berserker", "enemy"), Vector2(223, 184))
	# Switch teams only for this isolated duel.
	commander.side = "ally"
	commander.attack_direction = 0
	var soldier := UnitInstance.new(UnitData.new("enemy_archer", "enemy"), Vector2(677, 184))
	battle.setup([commander], [soldier])
	field.set_battle(battle)
	field.set_units(battle.allies, battle.enemies)
	assert(field._views[soldier.uid]._profile == "dawn_enemy_archer")
	var dir := OS.get_environment("AVT_PREVIEW_DIR")
	assert(not dir.is_empty())
	assert(field._views[commander.uid]._profile == "dawn_berserker")
	assert(is_equal_approx(field._views[soldier.uid]._sprite_scale, field._views[commander.uid]._sprite_scale))
	root.canvas_transform = Transform2D(0.0, Vector2(450, 180)).scaled_local(Vector2(1.53, 1.53)).translated_local(Vector2(-450, -178))
	await RenderingServer.frame_post_draw
	var still := root.get_texture().get_image()
	var result := still.save_png(dir.path_join("scale.png"))
	assert(result == OK)
	root.canvas_transform = Transform2D.IDENTITY
	for i in range(125):
		battle.step(0.05)
		for event in battle.drain_events():
			field.handle_event(event)
		await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image().get_region(Rect2i(114, 57, 672, 210))
		result = shot.save_png(dir.path_join(str(i) + ".png"))
		assert(result == OK)
	quit()

# Record a skirmish with normal targeting, movement, attacks and healing.
extends SceneTree

func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	seed(4242)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(900, 340)
	var field := preload("res://src/ui/battle_field.gd").new()
	field.size = root.size
	root.add_child(field)
	var battle := BattleSystem.new()
	var allies := []
	var enemies := []
	for data in [["guardian", 289, 89], ["lancer", 242, 245], ["healer", 110, 211], ["archer", 154, 119]]:
		allies.append(UnitInstance.new(UnitData.new(data[0], "ally"), Vector2(data[1],data[2])))
	var opponents := [["swarmer", 610, 85], ["armored", 638, 253], ["enemy_archer", 787, 154], ["swarmer", 716, 208]]
	if "--frontier" in OS.get_cmdline_user_args():
		# Editor-only matchup to review all four new Dawn profiles.
		opponents = [["bruiser", 600, 86], ["runner", 565, 166], ["orc_king", 639, 254], ["priest_light", 781, 161]]
	for data in opponents:
		enemies.append(UnitInstance.new(UnitData.new(data[0], "enemy"), Vector2(data[1],data[2])))
	battle.setup(allies, enemies)
	field.set_battle(battle)
	field.set_units(battle.allies, battle.enemies)
	var dir := OS.get_environment("AVT_PREVIEW_DIR")
	for i in range(125):
		battle.step(.05)
		for event in battle.drain_events():
			field.handle_event(event)
		await process_frame
		RenderingServer.force_draw()
		var result := root.get_texture().get_image().save_png(dir.path_join(str(i)+".png"))
		assert(result == OK)
	quit()

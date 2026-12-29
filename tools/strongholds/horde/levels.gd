# F6 runs a looping range. Only the test controls target order and keeps units stationary.
extends Node

const Field = preload("res://src/ui/battle_field.gd")
var field := Field.new()
var battle := BattleSystem.new()
var shooter := UnitInstance.new(UnitData.new("archer", "ally"), Vector2(324, 170))
var targets := []
var next := 0
var remaining := 0.4
var frames := 0
var output := OS.get_environment("AVT_PREVIEW_DIR")

func _ready() -> void:
	if "--raised-bow" in OS.get_cmdline_user_args():
		shooter = UnitInstance.summoned("raised_bow", shooter.position)
		shooter.rise_remaining = 0.0
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_window().size = Vector2i(900, 680)
	field.size = Vector2(900, 340)
	add_child(field)
	get_viewport().canvas_transform = Transform2D(0.0, Vector2(450,340)).scaled_local(Vector2(2,2)).translated_local(Vector2(-450,-170))
	for y in [70, 170, 270]:
		var target := UnitInstance.new(UnitData.new("swarmer","enemy"), Vector2(576,y))
		target.face_point(shooter.position)
		targets.append(target)
	battle.setup([shooter],targets)
	field.set_units([shooter],targets)
	if not output.is_empty():
		RenderingServer.frame_post_draw.connect(_capture)

func _process(delta: float) -> void:
	remaining -= delta
	shooter.cooldown = maxf(0, shooter.cooldown - delta)
	if remaining > 0 or shooter.cooldown > 0:
		return
	var target: UnitInstance = targets[next]
	target.hp = target.data.max_hp
	shooter.face_point(target.position)
	battle._try_attack(shooter, target)
	for event in battle.drain_events():
		field.handle_event(event)
	var shot: Dictionary = field._traces.back()
	var anchor: Vector2 = field._views[shooter.uid]._bow_arm.global_position
	var expected := anchor.direction_to(Vector2(target.position.x, target.position.y + anchor.y - shooter.position.y))
	assert(shot.from.direction_to(shot.to).is_equal_approx(expected))
	var arm: Sprite2D = field._views[shooter.uid]._bow_arm
	assert(arm.visible and Vector2.RIGHT.rotated(arm.rotation).is_equal_approx(expected))
	print("Target ",next+1," angle ",snappedf(rad_to_deg(arm.rotation),0.1))
	next = (next+1) % targets.size()
	remaining = maxf(1.0,shooter.cooldown)

func _capture() -> void:
	var result := get_viewport().get_texture().get_image().save_png(output.path_join(str(frames)+".png"))
	assert(result == OK)
	frames += 1
	if frames == 60:
		RenderingServer.frame_post_draw.disconnect(_capture)
		get_tree().quit()

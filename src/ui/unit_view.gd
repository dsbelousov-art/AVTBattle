extends Node2D

const AnimationCatalog := preload("res://src/ui/unit_animation.gd")

const UNIT_SPRITE_SIZES := {
	"guardian": Vector2(56, 56),
	"archer": Vector2(56, 56),
	"healer": Vector2(56, 56),
	"swarmer": Vector2(56, 56),
	"runner": Vector2(56, 56),
	"enemy_archer": Vector2(56, 56),
	"armored": Vector2(56, 56),
	"bruiser": Vector2(56, 56),
	"necromancer": Vector2(56, 56)
}

var unit: UnitInstance
var target_position: Vector2
const HEAL_DURATION := 0.78
var _heal_remaining := 0.0
var _hit_flash: float = 0.0
var _pulse: float = 0.0
var _level_flash: float = 0.0
var _sprite: AnimatedSprite2D
var _sprite_scale: float = 1.0
var _sprite_tint := Color.WHITE
var _action_playing: bool = false
var _dying: bool = false
var _death_finished: bool = false
var _attack_alternate: bool = false
var _profile: String = ""
var _skin := ""
var _stride_phase := 0.0
# Two 220-pixel stance phases in the native walk sheet.
const HD_STRIDE := 440.0
var _motion_origin: Vector2
var _travel_x := 0.0
var _walking := false
var _step_remaining := 0.0
var _look := Vector2.RIGHT
var _left := false
var _pending_look := Vector2.ZERO
var _turn_time := 0.0
var _hurt_cooldown: float = 0.0
var _timed_attack := false
var _bow_arm: Sprite2D
var _aim := 0.0
const DRAW_POINTS := {"dawn_enemy_archer": Vector2(-63, -408), "chaos_bow": Vector2(-128, -367),
	"raised_bow": Vector2(-108, -459)}
const ARROW_LENGTH := {"dawn_enemy_archer": 317.0, "chaos_bow": 328.0, "raised_bow": 423.0}
const BOW_TEXTURES := {
	"dawn_enemy_archer": preload("res://assets/tiny_rpg/dawn_archer/bow_arm.png"),
	"chaos_bow": preload("res://assets/tiny_rpg/horde_bow/bow_arm.png"),
	"raised_bow": preload("res://assets/tiny_rpg/raised_bow/bow_arm.png"),
}
const AIM_WEIGHT := [1.0, 0.95, 0.6, 0.2, 0.0, 0.0, 0.0, 0.0, 0.0]
var battle_time_scale := 1.0:
	set(value):
		battle_time_scale = value
		if _timed_attack:
			_sprite.speed_scale = value

func is_bow_archer() -> bool:
	return DRAW_POINTS.has(_profile)

func aim_shot(target: Vector2) -> Dictionary:
	# The bow and the tip share the line from the draw hand to shoulder height.
	if absf(target.x - position.x) > 0.01:
		_left = target.x < position.x
	_sprite.flip_h = not _left
	var facing := Vector2.LEFT if _left else Vector2.RIGHT
	var factor := scale.x * _sprite_scale
	var draw_point: Vector2 = DRAW_POINTS[_profile]
	var arrow_scale := factor * float(ARROW_LENGTH[_profile]) / 317.0
	var nock := transform * (Vector2(0, _foot_y()) + Vector2(facing.x * absf(draw_point.x), draw_point.y) * _sprite_scale)
	var end := target + Vector2(0, nock.y - position.y)
	var direction := nock.direction_to(end)
	_aim = facing.angle_to(direction)
	_sync_bow()
	return {"from": nock + direction * (317.0 * arrow_scale), "to": end, "arrow_scale": arrow_scale,
		"contact": nock.distance_to(end) <= 317.0 * arrow_scale}

func _sync_bow() -> void:
	if _bow_arm == null:
		return
	_bow_arm.visible = is_bow_archer() and _sprite.animation == &"attack_01"
	if not _bow_arm.visible:
		return
	_bow_arm.frame = _sprite.frame
	var draw_point: Vector2 = DRAW_POINTS[_profile]
	var pivot := Vector2(draw_point.x if _left else -draw_point.x, draw_point.y)
	_bow_arm.position = pivot
	_bow_arm.flip_h = not _left
	_bow_arm.offset = Vector2(0, 100 - _bow_arm.texture.get_height() / 6.0) - pivot
	_bow_arm.rotation = _aim * AIM_WEIGHT[_sprite.frame]

func setup(model: UnitInstance, screen_position: Vector2, skin: String = "") -> void:
	_skin = skin
	unit = model
	_motion_origin = unit.position
	_set_look(unit.facing_vector())
	target_position = screen_position
	position = screen_position
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not _skin.is_empty() or AnimationCatalog.supports(unit):
		_profile = _skin if not _skin.is_empty() else AnimationCatalog.profile_for(unit)
		_sprite = AnimatedSprite2D.new()
		add_child(_sprite)
		_sprite_tint = Color.WHITE if not _skin.is_empty() else AnimationCatalog.modulation_for(unit.data.id)
		_sprite_scale = AnimationCatalog.configure(_sprite, unit, _foot_y(), UNIT_SPRITE_SIZES.get(unit.data.texture_id, Vector2(56, 56)), _skin)
		_sprite.animation_finished.connect(_on_animation_finished)
		_sprite.animation_changed.connect(_sync_bow)
		_sprite.frame_changed.connect(_sync_bow)

func flash_heal() -> void:
	if unit.is_alive() and not _dying:
		_heal_remaining = HEAL_DURATION

func flash_hit() -> void:
	_hit_flash = 0.16
	if unit.rise_remaining > 0.0:
		return
	if _profile == "dawn_runner" and (_walking or unit.moving_remaining > 0.0):
		return
	if _sprite != null and unit.is_alive() and not _dying and not _action_playing and _hurt_cooldown <= 0.0:
		_action_playing = true
		_hurt_cooldown = 0.35
		_sprite.play("hurt")

func flash_attack(kind: String = "attack") -> void:
	if kind == "enrage" and not _profile.begins_with("dawn_") and _profile != "abyss_demon":
		return
	if _profile.begins_with("dawn_") and _action_playing and kind == "attack" and _sprite.animation in ["summon", "aoe", "enrage"]:
		return
	_pulse = 0.0 if _profile == "dawn_priest_light" or is_bow_archer() or _profile.begins_with("chaos_") else 0.14
	if _sprite != null and unit.is_alive() and not _dying:
		_set_look(unit.facing_vector())
		_attack_alternate = not _attack_alternate
		_action_playing = true
		var action := AnimationCatalog.attack_for(unit, _attack_alternate, kind, _skin)
		if is_bow_archer() and _bow_arm == null:
			_bow_arm = Sprite2D.new()
			_bow_arm.hframes = 3
			_bow_arm.vframes = 3
			_bow_arm.show_behind_parent = true
			_sprite.add_child(_bow_arm)
		if is_bow_archer():
			_bow_arm.texture = BOW_TEXTURES[_profile]
		_timed_attack = kind in ["attack", "heal"]
		if _timed_attack:
			# The battle has just set the cooldown, including attack rate modifiers.
			var interval := unit.cooldown if unit.cooldown > 0 else 1.0 / maxf(unit.data.attacks_per_second, 0.05)
			var frames := _sprite.sprite_frames
			var duration := 0.0
			for i in frames.get_frame_count(action):
				duration += frames.get_frame_duration(action, i)
			duration /= frames.get_animation_speed(action)
			_sprite.stop()
			_sprite.speed_scale = battle_time_scale
			_sprite.play(action, duration / interval)
		else:
			_sprite.speed_scale = 1.0
			_sprite.play(action)

func _reset_attack_speed() -> void:
	_timed_attack = false
	_sprite.speed_scale = 1.0

func flash_block() -> void:
	if _sprite != null and unit.is_alive() and not _dying:
		_action_playing = true
		_reset_attack_speed()
		_sprite.play("block" if _sprite.sprite_frames.has_animation("block") else "hurt")

func flash_level() -> void:
	_level_flash = 0.7

func play_death() -> void:
	if _dying:
		return
	_dying = true
	_heal_remaining = 0.0
	if _sprite != null:
		_action_playing = true
		_reset_attack_speed()
		_sprite.play("death")
	else:
		_death_finished = true
		visible = false

func restore_alive() -> void:
	if not _dying and not _death_finished:
		return
	_dying = false
	_death_finished = false
	_action_playing = false
	visible = true
	if _sprite != null:
		_sprite.play("idle")

func should_be_visible() -> bool:
	return unit.is_alive() or (_dying and not _death_finished)

func _on_animation_finished() -> void:
	_reset_attack_speed()
	if _sprite.animation == "death":
		_death_finished = true
		visible = false
		return
	_action_playing = false
	if unit.is_alive() and not _dying:
		_sprite.play("idle")

func _foot_y() -> float:
	return 30.0

func _set_look(direction: Vector2) -> void:
	_look = direction
	if absf(direction.x) > 0.01:
		_left = direction.x < 0.0
	_turn_time = 0.0

func _update_motion(delta: float) -> void:
	# Measure net travel in field coordinates, independently of screen interpolation.
	_step_remaining = maxf(0.0, _step_remaining - delta)
	var threshold := 3.0 if _walking else 6.0
	if _motion_origin.distance_squared_to(unit.position) >= threshold * threshold:
		var travel := unit.position - _motion_origin
		_travel_x = signf(travel.x) if absf(travel.x) > travel.length() * 0.3 else 0.0
		_motion_origin = unit.position
		_step_remaining = 0.22
	_walking = _step_remaining > 0.0
	if _action_playing or _dying:
		_turn_time = 0.0
		return
	var direction := unit.facing_vector()
	if direction != _pending_look:
		_pending_look = direction
		_turn_time = 0.0
	if direction != _look:
		_turn_time += delta
		if _turn_time >= 0.15:
			_set_look(direction)

func _process(delta: float) -> void:
	var previous := position
	_update_motion(delta)
	if _walking or position.distance_squared_to(target_position) > 4.0:
		position = position.lerp(target_position, 1.0 - exp(-delta * 13.0))
	_heal_remaining = maxf(0.0, _heal_remaining - delta * battle_time_scale)
	_hit_flash = maxf(0.0, _hit_flash - delta)
	_pulse = maxf(0.0, _pulse - delta)
	_level_flash = maxf(0.0, _level_flash - delta)
	_hurt_cooldown = maxf(0.0, _hurt_cooldown - delta)
	if _sprite != null:
		var new_profile := _skin if not _skin.is_empty() else AnimationCatalog.profile_for(unit)
		if new_profile != _profile and not _dying:
			_action_playing = false
			_reset_attack_speed()
			_profile = new_profile
			_sprite_scale = AnimationCatalog.configure(_sprite, unit, _foot_y(), UNIT_SPRITE_SIZES.get(unit.data.texture_id, Vector2(56, 56)), _skin)
		_sprite.flip_h = not _left if _profile in AnimationCatalog.HD_SHEETS else _left
		_sprite.modulate = _sprite_tint * (Color(2.2, 2.2, 2.2) if _hit_flash > 0.0 else Color.WHITE)
		_sprite.scale = Vector2.ONE * _sprite_scale * (1.06 if _pulse > 0.0 else 1.0)
		if _profile == "dawn_runner" and _walking and _sprite.animation == "hurt":
			_action_playing = false
		if unit.is_alive() and unit.rise_remaining > 0.0 and _sprite.sprite_frames.has_animation("rise"):
			_sprite.animation = "rise"
			_sprite.pause()
			var count := _sprite.sprite_frames.get_frame_count("rise")
			_sprite.frame = clampi(int((1.0 - unit.rise_remaining / UnitInstance.RISE_TIME) * count), 0, count - 1)
		elif unit.is_alive() and not _action_playing:
			var animation := "walk" if _walking else "idle"
			if _sprite.animation != animation:
				_sprite.play(animation)
			# Face the target through a retreat. Only reverse the walking cycle.
			var backwards := _travel_x > 0.0 if _left else _travel_x < 0.0
			var stride_sign := -1.0 if backwards else 1.0
			if _walking and _profile in AnimationCatalog.HD_SHEETS:
				# Use visible travel, including interpolation, to keep planted boots still.
				_sprite.pause()
				var cycle := HD_STRIDE * _sprite_scale * scale.x
				_stride_phase = fposmod(_stride_phase + stride_sign * previous.distance_to(position) / cycle, 1.0)
				var count := _sprite.sprite_frames.get_frame_count("walk")
				_sprite.frame = roundi(_stride_phase * count) % count
			elif _walking:
				if signf(_sprite.get_playing_speed()) != stride_sign:
					_sprite.play("walk", stride_sign, backwards)
			else:
				_stride_phase = 0.0
	queue_redraw()

func _draw() -> void:
	if unit == null:
		return
	var sprite_size: Vector2 = UNIT_SPRITE_SIZES.get(unit.data.texture_id, Vector2(56, 56))
	if _pulse > 0.0:
		sprite_size *= 1.06
	var foot_y: float = _foot_y()
	var sprite_origin := Vector2(-sprite_size.x / 2.0, foot_y - sprite_size.y * 0.96875)
	draw_set_transform(Vector2(2, foot_y - 2.0), 0.0, Vector2(1.0, 0.25))
	draw_circle(Vector2.ZERO, sprite_size.x * (0.50 if _profile == "chaos_rider" else 0.27), Color(0, 0, 0, 0.45))
	draw_set_transform(Vector2.ZERO)
	var face_left: bool = _left
	if _sprite == null:
		var sprite_modulate := Color(2.2, 2.2, 2.2) if _hit_flash > 0.0 else Color.WHITE
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1.0 if face_left else 1.0, 1.0))
		var texture := UnitArt.portrait(unit.data.texture_id)
		if texture != null:
			draw_texture_rect(texture, Rect2(sprite_origin, sprite_size), false, sprite_modulate)
		draw_set_transform(Vector2.ZERO)
	if _heal_remaining > 0.0:
		_draw_heal(1.0 - _heal_remaining / HEAL_DURATION)
	if _level_flash > 0.0:
		draw_arc(Vector2(0, foot_y - sprite_size.y * 0.5), sprite_size.x * 0.43, 0, TAU, 32, UITheme.GOLD, 3.0, true)
	var bar_width: float = clampf(sprite_size.x * 0.62, 36.0, 84.0)
	var bar_y: float = sprite_origin.y - 7.0
	if _profile == "dawn_orc_king":
		bar_y -= 58.0
	elif _profile in AnimationCatalog.HD_SHEETS:
		bar_y -= 42.0 if _profile in ["abyss_demon", "wraith"] else 24.0
	elif _profile in ["chaos_rider", "dawn_bruiser", "dawn_priest_light"]:
		bar_y -= 9.0
	draw_rect(Rect2(-bar_width / 2.0, bar_y, bar_width, 6), Color("#080c16"))
	draw_rect(Rect2(-bar_width / 2.0, bar_y, bar_width * unit.health_ratio(), 6), UITheme.GREEN if unit.side == "ally" else UITheme.RED)
	if unit.shield_hp > 0.0:
		var shield_ratio := clampf(unit.shield_hp / unit.data.max_hp, 0.0, 1.0)
		draw_rect(Rect2(-bar_width / 2.0, bar_y - 3, bar_width * shield_ratio, 2), UITheme.BLUE)
	if unit.side == "ally":
		draw_rect(Rect2(-bar_width / 2.0, bar_y + 7, bar_width, 3), Color("#080c16"))
		draw_rect(Rect2(-bar_width / 2.0, bar_y + 7, bar_width * unit.experience_ratio(), 3), Color("#c793ff"))

# The two tusks cradle a stone like the one on the shaman's staff.
const HEAL_SIGIL := [
	"    .+.    ",
	"   .++o.   ",
	"  .++ooo.  ",
	" . .+oo. . ",
	".+. .o. .+.",
	".+. ... .+.",
	".+o.   .o+.",
	" .+oo.oo+. ",
	"  ..o+o..  ",
	"    .o.    ",
	"     .     ",
]

var _heal_sigil: Texture2D

static func _make_heal_sigil(jade: Color, mint: Color) -> Texture2D:
	var palette := {".": Color("2a4235"), "o": jade, "+": mint}
	var image := Image.create_empty(11, 11, false, Image.FORMAT_RGBA8)
	for y in HEAL_SIGIL.size():
		var row: String = HEAL_SIGIL[y]
		for x in row.length():
			if row[x] != " ":
				image.set_pixel(x, y, palette[row[x]])
	return ImageTexture.create_from_image(image)

func _draw_heal(t: float) -> void:
	var pulse := smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(0.48, 0.94, t))
	var width := 36.0 if _profile == "chaos_rider" else 26.0
	var radius := width * (0.65 + 0.35 * smoothstep(0.0, 0.32, t))
	var base := Vector2(0, _foot_y() - 2)
	var jade := Color("d79036") if unit.side == "enemy" else Color("79a681")
	var mint := Color("fff1a4") if unit.side == "enemy" else Color("c2d09f")
	if _heal_sigil == null:
		_heal_sigil = _make_heal_sigil(jade, mint)
	draw_set_transform(base, 0, Vector2(1, 0.31))
	for i in 4:
		draw_circle(Vector2.ZERO, radius + 3 - i * 4, Color(jade, 0.035 * pulse))
	draw_arc(Vector2.ZERO, radius, -0.46, PI + 0.46, 40, Color(jade, 0.25 * pulse), 6.0, true)
	draw_arc(Vector2.ZERO, radius, -0.36, PI + 0.36, 40, Color(mint, pulse), 1.8, true)
	draw_arc(Vector2.ZERO, radius - 4, 0.42, PI - 0.42, 32, Color(jade, pulse), 2.0, true)
	draw_set_transform(Vector2.ZERO)
	for i in 7:
		var phase := clampf((t - ((i * 3 + 2) % 7) * 0.034) / 0.79, 0, 1)
		var alpha := smoothstep(0.0, 0.18, phase) * (1.0 - smoothstep(0.56, 1.0, phase))
		var offset := (i - 3) / 3.0
		var height := 30.0 + i * 1.9 if i % 3 == 0 else 18.0 + i
		var pos := base + Vector2(radius * offset * (0.78 + 0.15 * phase), 4 - height * phase)
		if i % 3 == 0 and unit.side == "enemy":
			for ray in 8:
				var spoke := Vector2.RIGHT.rotated(ray * TAU / 8)
				draw_line(pos + spoke * 3, pos + spoke * 5, Color(jade, alpha), 1.0)
			draw_circle(pos, 2, Color(mint, alpha))
		elif i % 3 == 0:
			var size := 1.15 if i == 3 else 1.0
			draw_set_transform(pos.round(), 0, Vector2.ONE * size)
			draw_texture(_heal_sigil, Vector2(-5, -5), Color(Color.WHITE, alpha))
			draw_set_transform(Vector2.ZERO)
		else:
			draw_set_transform(pos, PI / 4.0)
			draw_rect(Rect2(-1, -1, 2, 2), Color(mint, alpha))
			draw_set_transform(Vector2.ZERO)

func hover_text() -> String:
	var lines := PackedStringArray([
		"%s   ·   Ур. %d" % [unit.data.display_name, unit.level],
		"Здоровье   %d / %d" % [ceili(unit.hp), roundi(unit.data.max_hp)]
	])
	if unit.shield_hp > 0:
		lines.append("Щит   %d" % ceili(unit.shield_hp))
	var states := PackedStringArray()
	if unit.stun_remaining > 0:
		states.append("Оглушён")
	if unit.invulnerable_remaining > 0:
		states.append("Неуязвим")
	if unit.marked_remaining > 0:
		states.append("Метка")
	if unit.link_remaining > 0:
		states.append("Связь")
	if unit.burn_remaining > 0:
		states.append("Горение")
	if unit.slow_remaining > 0:
		states.append("Замедление")
	for i in range(0, states.size(), 2):
		lines.append(" · ".join(states.slice(i, i + 2)))
	return "\n".join(lines)

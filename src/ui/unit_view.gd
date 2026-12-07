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
	"dealer": Vector2(56, 56)
}

var unit: UnitInstance
var target_position: Vector2
var _hit_flash: float = 0.0
var _pulse: float = 0.0
var _level_flash: float = 0.0
var compact: bool = false
var _sprite: AnimatedSprite2D
var _sprite_scale: float = 1.0
var _sprite_tint := Color.WHITE
var _action_playing: bool = false
var _dying: bool = false
var _death_finished: bool = false
var _attack_alternate: bool = false
var _profile: String = ""
var _hurt_cooldown: float = 0.0

func setup(model: UnitInstance, screen_position: Vector2) -> void:
	unit = model
	target_position = screen_position
	position = screen_position
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if AnimationCatalog.supports(unit):
		_profile = AnimationCatalog.profile_for(unit)
		_sprite = AnimatedSprite2D.new()
		add_child(_sprite)
		_sprite_tint = AnimationCatalog.modulation_for(unit.data.id)
		_sprite_scale = AnimationCatalog.configure(_sprite, unit, _foot_y(), UNIT_SPRITE_SIZES.get(unit.data.texture_id, Vector2(56, 56)))
		_sprite.animation_finished.connect(_on_animation_finished)

func flash_hit() -> void:
	_hit_flash = 0.16
	if _sprite != null and unit.is_alive() and not _dying and not _action_playing and _hurt_cooldown <= 0.0:
		_action_playing = true
		_hurt_cooldown = 0.35
		_sprite.play("hurt")

func flash_attack(kind: String = "attack") -> void:
	_pulse = 0.14
	if _sprite != null and unit.is_alive() and not _dying:
		_attack_alternate = not _attack_alternate
		_action_playing = true
		_sprite.play(AnimationCatalog.attack_for(unit, _attack_alternate, kind))

func flash_block() -> void:
	if _sprite != null and unit.is_alive() and not _dying:
		_action_playing = true
		_sprite.play("block")

func flash_level() -> void:
	_level_flash = 0.7

func play_death() -> void:
	if _dying:
		return
	_dying = true
	if _sprite != null:
		_action_playing = true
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
	if _sprite.animation == "death":
		_death_finished = true
		visible = false
		return
	_action_playing = false
	if unit.is_alive() and not _dying:
		_sprite.play("idle")

func _foot_y() -> float:
	return 50.0

func _faces_left() -> bool:
	var facing := unit.facing_vector()
	if absf(facing.x) > 0.01:
		return facing.x < 0.0
	return unit.side == "enemy"

func _process(delta: float) -> void:
	position = position.lerp(target_position, 1.0 - exp(-delta * 13.0))
	_hit_flash = maxf(0.0, _hit_flash - delta)
	_pulse = maxf(0.0, _pulse - delta)
	_level_flash = maxf(0.0, _level_flash - delta)
	_hurt_cooldown = maxf(0.0, _hurt_cooldown - delta)
	if _sprite != null:
		var new_profile := AnimationCatalog.profile_for(unit)
		if new_profile != _profile:
			_profile = new_profile
			_sprite_scale = AnimationCatalog.configure(_sprite, unit, _foot_y(), UNIT_SPRITE_SIZES.get(unit.data.texture_id, Vector2(56, 56)))
		_sprite.flip_h = _faces_left()
		_sprite.modulate = _sprite_tint * (Color(2.2, 2.2, 2.2) if _hit_flash > 0.0 else Color.WHITE)
		_sprite.scale = Vector2.ONE * _sprite_scale * (1.06 if _pulse > 0.0 else 1.0)
		if unit.is_alive() and not _action_playing:
			var animation := "walk" if position.distance_squared_to(target_position) > 4.0 else "idle"
			if _sprite.animation != animation:
				_sprite.play(animation)
	queue_redraw()

func _draw() -> void:
	if unit == null:
		return
	var sprite_size: Vector2 = UNIT_SPRITE_SIZES.get(unit.data.texture_id, Vector2(56, 56))
	if _pulse > 0.0:
		sprite_size *= 1.06
	var foot_y: float = _foot_y()
	var radius: float = maxf(18.0, sprite_size.x * 0.28)
	var sprite_origin := Vector2(-sprite_size.x / 2.0, foot_y - sprite_size.y * 0.96875)
	draw_set_transform(Vector2(2, foot_y - 2.0), 0.0, Vector2(1.0, 0.25))
	draw_circle(Vector2.ZERO, sprite_size.x * 0.27, Color(0, 0, 0, 0.45))
	draw_set_transform(Vector2.ZERO)
	var facing := unit.facing_vector()
	var face_left: bool = _faces_left()
	if _sprite == null:
		var sprite_modulate := Color(2.2, 2.2, 2.2) if _hit_flash > 0.0 else Color.WHITE
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1.0 if face_left else 1.0, 1.0))
		var texture := UnitArt.static_texture(unit.data.texture_id)
		if texture != null:
			draw_texture_rect(texture, Rect2(sprite_origin, sprite_size), false, sprite_modulate)
		draw_set_transform(Vector2.ZERO)
	if _level_flash > 0.0:
		draw_arc(Vector2(0, foot_y - sprite_size.y * 0.5), sprite_size.x * 0.43, 0, TAU, 32, UITheme.GOLD, 3.0, true)
	var perpendicular := Vector2(-facing.y, facing.x)
	var arrow_tip := facing * (radius + 13.0)
	draw_line(facing * (radius + 2.0), arrow_tip, UITheme.GOLD if unit.side == "ally" else UITheme.RED, 2.0, true)
	draw_colored_polygon(PackedVector2Array([arrow_tip + facing * 3.0, arrow_tip - facing * 4.0 + perpendicular * 4.0, arrow_tip - facing * 4.0 - perpendicular * 4.0]), UITheme.GOLD if unit.side == "ally" else UITheme.RED)
	var font := ThemeDB.fallback_font
	var bar_width: float = clampf(sprite_size.x * 0.62, 36.0, 84.0)
	var bar_y: float = sprite_origin.y - 7.0
	draw_rect(Rect2(-bar_width / 2.0, bar_y, bar_width, 6), Color("#080c16"))
	draw_rect(Rect2(-bar_width / 2.0, bar_y, bar_width * unit.health_ratio(), 6), UITheme.GREEN if unit.side == "ally" else UITheme.RED)
	if unit.shield_hp > 0.0:
		var shield_ratio := clampf(unit.shield_hp / unit.data.max_hp, 0.0, 1.0)
		draw_rect(Rect2(-bar_width / 2.0, bar_y - 3, bar_width * shield_ratio, 2), UITheme.BLUE)
	if unit.side == "ally":
		draw_rect(Rect2(-bar_width / 2.0, bar_y + 7, bar_width, 3), Color("#080c16"))
		draw_rect(Rect2(-bar_width / 2.0, bar_y + 7, bar_width * unit.experience_ratio(), 3), Color("#c793ff"))
	if compact and not unit.data.is_boss:
		return
	var name_size: int = 11
	var display := unit.data.display_name + ("  Ур.%d" % unit.level if unit.side == "ally" or unit.level > 1 else "")
	if unit.stun_remaining > 0.0:
		display += "  Оглушён"
	elif unit.invulnerable_remaining > 0.0:
		display += "  Неуязвим"
	elif unit.marked_remaining > 0.0:
		display += "  Метка"
	elif unit.link_remaining > 0.0:
		display += "  Связь"
	var name_width := font.get_string_size(display, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x
	draw_string(font, Vector2(-name_width / 2.0, foot_y + 13), display, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size, UITheme.TEXT)
	var hp_text := "%d/%d" % [ceili(unit.hp), roundi(unit.data.max_hp)]
	var hp_width := font.get_string_size(hp_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	draw_string(font, Vector2(-hp_width / 2.0, foot_y + 25), hp_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, UITheme.MUTED)

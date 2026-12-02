extends Node2D

const UNIT_TEXTURES := {
	"guardian": preload("res://assets/units/guardian.png"),
	"archer": preload("res://assets/units/archer.png"),
	"healer": preload("res://assets/units/healer.png"),
	"swarmer": preload("res://assets/units/swarmer.png"),
	"runner": preload("res://assets/units/runner.png"),
	"armored": preload("res://assets/units/armored.png"),
	"bruiser": preload("res://assets/units/bruiser.png"),
	"dealer": preload("res://assets/units/dealer.png"),
	"enemy_archer": preload("res://assets/units/enemy_archer.png")
}

const UNIT_SPRITE_SIZES := {
	"guardian": Vector2(96, 96),
	"archer": Vector2(96, 96),
	"healer": Vector2(96, 96),
	"swarmer": Vector2(96, 96),
	"runner": Vector2(96, 96),
	"enemy_archer": Vector2(96, 96),
	"armored": Vector2(96, 96),
	"bruiser": Vector2(144, 144),
	"dealer": Vector2(152, 152)
}

var unit: UnitInstance
var target_position: Vector2
var _hit_flash: float = 0.0
var _pulse: float = 0.0
var _level_flash: float = 0.0

func setup(model: UnitInstance, screen_position: Vector2) -> void:
	unit = model
	target_position = screen_position
	position = screen_position
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func flash_hit() -> void:
	_hit_flash = 0.16

func flash_attack() -> void:
	_pulse = 0.14

func flash_level() -> void:
	_level_flash = 0.7

func _process(delta: float) -> void:
	position = position.lerp(target_position, 1.0 - exp(-delta * 13.0))
	_hit_flash = maxf(0.0, _hit_flash - delta)
	_pulse = maxf(0.0, _pulse - delta)
	_level_flash = maxf(0.0, _level_flash - delta)
	queue_redraw()

func _draw() -> void:
	if unit == null:
		return
	var is_boss: bool = unit.data.id in ["bruiser", "dealer"]
	var sprite_size: Vector2 = UNIT_SPRITE_SIZES.get(unit.data.id, Vector2(72, 72))
	if _pulse > 0.0:
		sprite_size *= 1.06
	var foot_y: float = 64.0 if is_boss else 50.0
	var radius: float = maxf(18.0, sprite_size.x * 0.28)
	var sprite_origin := Vector2(-sprite_size.x / 2.0, foot_y - sprite_size.y * 0.96875)
	draw_set_transform(Vector2(2, foot_y - 2.0), 0.0, Vector2(1.0, 0.25))
	draw_circle(Vector2.ZERO, sprite_size.x * 0.27, Color(0, 0, 0, 0.45))
	draw_set_transform(Vector2.ZERO)
	var facing := unit.facing_vector()
	var face_left: bool = unit.side == "enemy"
	if absf(facing.x) > 0.01:
		face_left = facing.x < 0.0
	var sprite_modulate := Color(2.2, 2.2, 2.2) if _hit_flash > 0.0 else Color.WHITE
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1.0 if face_left else 1.0, 1.0))
	draw_texture_rect(UNIT_TEXTURES[unit.data.id], Rect2(sprite_origin, sprite_size), false, sprite_modulate)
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
	if unit.side == "ally":
		draw_rect(Rect2(-bar_width / 2.0, bar_y + 7, bar_width, 3), Color("#080c16"))
		draw_rect(Rect2(-bar_width / 2.0, bar_y + 7, bar_width * unit.experience_ratio(), 3), Color("#c793ff"))
	var name_size: int = 11
	var display := unit.data.display_name + ("  Ур.%d" % unit.level if unit.side == "ally" or unit.level > 1 else "")
	var name_width := font.get_string_size(display, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x
	draw_string(font, Vector2(-name_width / 2.0, foot_y + 13), display, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size, UITheme.TEXT)
	var hp_text := "%d/%d" % [ceili(unit.hp), roundi(unit.data.max_hp)]
	var hp_width := font.get_string_size(hp_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	draw_string(font, Vector2(-hp_width / 2.0, foot_y + 25), hp_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, UITheme.MUTED)

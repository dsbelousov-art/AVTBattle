class_name UnitAnimation
extends RefCounted

static var _cache: Dictionary = {}
static var _metrics_cache: Dictionary = {}

static func supports(unit: UnitInstance) -> bool:
	return not profile_for(unit).is_empty()

static func profile_for(unit: UnitInstance) -> String:
	match unit.data.texture_id:
		"guardian": return "knight" if unit.level >= 3 else "soldier"
		"archer": return "archer" if unit.level >= 3 else "soldier"
		"healer": return "wizard" if not battle_staff_type(unit).is_empty() else "priest"
	return UnitArt.profile_for(unit.data.texture_id)

static func uses_ranged_soldier(unit: UnitInstance) -> bool:
	return unit.data.texture_id == "archer" and unit.level < 3

static func preview_texture(unit: UnitInstance) -> Texture2D:
	var profile := profile_for(unit)
	if profile.is_empty():
		return UnitArt.portrait(unit.data.texture_id)
	var frames := _frames_for(profile, uses_ranged_soldier(unit))
	if frames.has_animation("idle") and frames.get_frame_count("idle") > 0:
		return UnitArt.crop_transparent(frames.get_frame_texture("idle", 0))
	return UnitArt.portrait(unit.data.texture_id)

static func battle_staff_type(unit: UnitInstance) -> String:
	var item: Variant = unit.equipment.get("weapon", {})
	if not item is Dictionary:
		return ""
	var type_id := str(item.get("type_id", ""))
	return type_id if type_id in ["ice_staff", "fire_staff"] else ""

static func has_purple_weapon(unit: UnitInstance) -> bool:
	var item: Variant = unit.equipment.get("weapon", {})
	if not item is Dictionary:
		return false
	var rarity := str(item.get("quality", ""))
	var rarities: Dictionary = BalanceData.get_data()["loot"]["rarities"]
	return int(rarities.get(rarity, {}).get("rank", 0)) >= 3

static func configure(sprite: AnimatedSprite2D, unit: UnitInstance, foot_y: float, target_size: Vector2) -> float:
	var profile := profile_for(unit)
	var metrics := _metrics(profile)
	var sprite_scale: float = target_size.y / 21.0
	sprite.sprite_frames = _frames_for(profile, uses_ranged_soldier(unit))
	sprite.show_behind_parent = true
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.modulate = modulation_for(unit.data.id)
	sprite.scale = Vector2.ONE * sprite_scale
	sprite.position = Vector2(0, foot_y + (50.0 - float(metrics["foot"])) * sprite_scale)
	sprite.play("idle")
	return sprite_scale

static func modulation_for(unit_id: String) -> Color:
	match unit_id:
		"enemy_archer": return Color.WHITE
		"armored", "colossus": return Color(0.82, 0.9, 1.08)
		"dark_priest": return Color(1.2, 1.08, 0.78)
		"puppeteer": return Color(0.92, 0.78, 1.18)
		"collector": return Color(1.1, 0.76, 0.76)
		"orc_king": return Color(1.25, 1.12, 0.82)
		_: return Color.WHITE

static func attack_for(unit: UnitInstance, alternate: bool, kind: String = "attack") -> String:
	var staff := battle_staff_type(unit)
	if kind == "heal" and staff.is_empty():
		return "heal_magic" if unit.level >= 3 else "heal"
	if kind == "summon":
		return "summon"
	if unit.data.id == "healer" and staff.is_empty():
		return "attack_01"
	if staff == "ice_staff":
		return "attack_01"
	if staff == "fire_staff":
		return "attack_02_magic"
	match unit.data.texture_id:
		"guardian":
			if unit.level >= 3 and has_purple_weapon(unit):
				return "attack_03"
		"archer":
			if unit.level < 3:
				return "shoot"
			return "attack_02" if has_purple_weapon(unit) else "attack_01"
		"lancer":
			if has_purple_weapon(unit):
				return "attack_03" if alternate else "attack_02"
			return "attack_01"
		"armored", "juggernaut":
			if alternate:
				return "block"
	return "attack_02" if alternate and _frames_for(profile_for(unit), uses_ranged_soldier(unit)).has_animation("attack_02") else "attack_01"

static func _metrics(profile: String) -> Dictionary:
	if _metrics_cache.has(profile):
		return _metrics_cache[profile]
	var texture: Texture2D = load("res://assets/tiny_rpg/%s/%s.png" % [profile, UnitArt.idle_file(profile)])
	var image := texture.get_image()
	var used := image.get_region(Rect2i(0, 0, 100, 100)).get_used_rect()
	_metrics_cache[profile] = {"height": used.size.y, "foot": used.end.y}
	return _metrics_cache[profile]

static func _frames_for(profile: String, ranged_soldier: bool = false) -> SpriteFrames:
	var key := profile + ("_ranged" if ranged_soldier else "")
	if _cache.has(key):
		return _cache[key]
	var frames := SpriteFrames.new()
	if profile == "soldier":
		_add_soldier(frames, ranged_soldier)
	else:
		_add_character(frames, profile)
	_cache[key] = frames
	return frames

static func _add_soldier(frames: SpriteFrames, ranged: bool) -> void:
	if ranged:
		_add(frames, "idle", "soldier", "attack03", 3.0, true, [6, 5])
		_add(frames, "walk", "soldier", "attack03", 4.0, true, [6, 5])
		_add(frames, "shoot", "soldier", "attack03", 12.0, false)
	else:
		_add(frames, "idle", "soldier", "idle", 6.0)
		_add(frames, "walk", "soldier", "walk", 10.0)
		_add(frames, "attack_01", "soldier", "attack01", 12.0, false)
		_add(frames, "attack_02", "soldier", "attack02", 12.0, false)
	_add(frames, "hurt", "soldier", "hurt", 10.0, false)
	_add(frames, "death", "soldier", "death", 8.0, false)

static func _add_character(frames: SpriteFrames, folder: String) -> void:
	_add(frames, "idle", folder, UnitArt.idle_file(folder), 6.0)
	_add(frames, "walk", folder, "walk", 10.0)
	if not frames.has_animation("walk"):
		_add(frames, "walk", folder, "walk01", 10.0)
	if not frames.has_animation("walk"):
		_add(frames, "walk", folder, "flying", 10.0)
	if not frames.has_animation("walk"):
		_add(frames, "walk", folder, UnitArt.idle_file(folder), 10.0)
	_add(frames, "attack_01", folder, "attack01", 12.0, false)
	if not frames.has_animation("attack_01"):
		_add(frames, "attack_01", folder, "attack", 12.0, false)
	_add(frames, "attack_02", folder, "attack02", 12.0, false)
	_add(frames, "attack_02_magic", folder, "attack02(with_magic_effects)", 12.0, false)
	if not frames.has_animation("attack_02_magic"):
		_add(frames, "attack_02_magic", folder, "attack02", 12.0, false)
	_add(frames, "attack_03", folder, "attack03", 12.0, false)
	_add(frames, "block", folder, "block", 10.0, false)
	_add(frames, "summon", folder, "summon", 10.0, false)
	_add(frames, "heal", folder, "heal", 10.0, false)
	_add(frames, "heal_magic", folder, "heal(with_magic_effects)", 10.0, false)
	_add(frames, "hurt", folder, "hurt", 10.0, false)
	_add(frames, "death", folder, "death", 8.0, false)
	if not frames.has_animation("death"):
		_add(frames, "death", folder, "hurt", 8.0, false)

static func _add(frames: SpriteFrames, animation: String, folder: String, file: String, fps: float, loops: bool = true, indices: Array = []) -> void:
	var path := "res://assets/tiny_rpg/%s/%s.png" % [folder, file]
	if not ResourceLoader.exists(path):
		return
	var texture: Texture2D = load(path)
	frames.add_animation(animation)
	frames.set_animation_speed(animation, fps)
	frames.set_animation_loop(animation, loops)
	var frame_indices: Array = indices if not indices.is_empty() else range(int(texture.get_width() / 100))
	for index in frame_indices:
		var frame := AtlasTexture.new()
		frame.atlas = texture
		frame.region = Rect2(index * 100, 0, 100, 100)
		frames.add_frame(animation, frame)

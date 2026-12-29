class_name UnitAnimation
extends RefCounted

# Legacy texture keys in the campaign are shared with other units and editor skins.
const DAWN_TEXTURES := {
	"priest_light": "priest_light",
	"swarmer": "swarmer", "runner": "runner", "enemy_archer": "enemy_archer",
	"armored": "bruiser", "bruiser": "armored", "berserker": "berserker", "orc_king": "knight"
}

const HD_SHEETS := UnitArt.HD_SHEETS

static var _cache: Dictionary = {}
static var _metrics_cache: Dictionary = {}

static func supports(unit: UnitInstance) -> bool:
	return not profile_for(unit).is_empty()

static func profile_for(unit: UnitInstance) -> String:
	if not unit.summon_kind.is_empty():
		return unit.summon_kind
	if unit.side == "enemy" and DAWN_TEXTURES.get(unit.data.id) == unit.data.texture_id:
		return "dawn_" + unit.data.id
	if unit.is_armored_warrior() and unit.data.texture_id == "guardian":
		return "chaos_iron"
	if unit.data.id == "healer" and unit.data.texture_id == "healer":
		match battle_staff_type(unit):
			"fire_staff": return "chaos_fire"
			"ice_staff": return "chaos_ice"
	return UnitArt.profile_for(unit.data.texture_id)

static func uses_ranged_soldier(unit: UnitInstance) -> bool:
	return profile_for(unit) == "soldier" and unit.data.id == "archer"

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

static func configure(sprite: AnimatedSprite2D, unit: UnitInstance, foot_y: float, target_size: Vector2, skin: String = "") -> float:
	var profile := skin if not skin.is_empty() else profile_for(unit)
	if profile in HD_SHEETS:
		# Original art at 1:1, with each action cropped around a shared foot pivot.
		var scale := target_size.y / 495.0
		if profile == "dawn_runner":
			scale *= 0.9
		if profile in ["raised_guard", "raised_bow"]:
			scale *= 0.88
		sprite.sprite_frames = _frames_for(profile)
		sprite.show_behind_parent = true
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sprite.modulate = Color.WHITE
		sprite.scale = Vector2.ONE * scale
		sprite.position = Vector2(0, foot_y)
		sprite.play("idle")
		return scale
	var metrics := _metrics(profile)
	var native_height := 29.0 if profile.begins_with("chaos_") or profile.begins_with("dawn_") else 21.0
	if profile == "chaos_rider":
		native_height = 36.0
	var sprite_scale: float = target_size.y / native_height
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
		"colossus": return Color(0.82, 0.9, 1.08)
		"dark_priest": return Color(1.2, 1.08, 0.78)
		"puppeteer": return Color(0.92, 0.78, 1.18)
		"collector": return Color(1.1, 0.76, 0.76)
		_: return Color.WHITE

static func attack_for(unit: UnitInstance, alternate: bool, kind: String = "attack", skin: String = "") -> String:
	var profile := skin if not skin.is_empty() else profile_for(unit)
	var frames := _frames_for(profile, profile == "soldier" and uses_ranged_soldier(unit))
	if profile == "wraith":
		return "summon"
	if profile.begins_with("dawn_") or profile in ["abyss_demon", "wraith", "raised_guard", "raised_bow"]:
		if kind in ["aoe", "summon", "enrage", "heal"] and frames.has_animation(kind):
			return kind
		return "attack_01"
	if kind == "heal" and frames.has_animation("heal") and profile_for(unit).begins_with("chaos_"):
		return "heal"
	var action := _preferred_attack(unit, alternate, kind)
	return action if frames.has_animation(action) else "attack_01"

static func _preferred_attack(unit: UnitInstance, alternate: bool, kind: String) -> String:
	var staff := battle_staff_type(unit)
	if kind == "heal" and profile_for(unit) == "warlock":
		return "attack_02_magic"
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
	if folder != "wraith":
		_add(frames, "attack_01", folder, "attack01", 12.0, false)
	if not frames.has_animation("attack_01"):
		_add(frames, "attack_01", folder, "attack", 12.0, false)
	_add(frames, "attack_02", folder, "attack02", 12.0, false)
	_add(frames, "attack_02_magic", folder, "attack02(with_magic_effects)", 12.0, false)
	if not frames.has_animation("attack_02_magic"):
		_add(frames, "attack_02_magic", folder, "attack02", 12.0, false)
	_add(frames, "attack_03", folder, "attack03", 12.0, false)
	_add(frames, "block", folder, "block", 10.0, false)
	if folder.begins_with("dawn_") or folder == "abyss_demon":
		_add(frames, "aoe", folder, "aoe", 12.0, false)
		_add(frames, "enrage", folder, "enrage", 12.0, false)
	if folder in ["raised_guard", "raised_bow"]:
		_add(frames, "rise", folder, "rise", 9.0 / UnitInstance.RISE_TIME, false)
	_add(frames, "summon", folder, "summon", 10.0, false)
	_add(frames, "heal", folder, "heal", 10.0, false)
	_add(frames, "heal_magic", folder, "heal(with_magic_effects)", 10.0, false)
	_add(frames, "hurt", folder, "hurt", 10.0, false)
	_add(frames, "death", folder, "death", 8.0, false)
	if not frames.has_animation("death"):
		_add(frames, "death", folder, "hurt", 8.0, false)

static func _add(frames: SpriteFrames, animation: String, folder: String, file: String, fps: float, loops: bool = true, indices: Array = []) -> void:
	var path := "res://assets/tiny_rpg/%s/%s.png" % [HD_SHEETS.get(folder, folder), file]
	if not ResourceLoader.exists(path):
		return
	var texture: Texture2D = load(path)
	frames.add_animation(animation)
	frames.set_animation_speed(animation, fps)
	frames.set_animation_loop(animation, loops)
	if folder in HD_SHEETS:
		var columns := 4 if file == "walk" else 3
		var rows := 8 if folder == "dawn_runner" and file == "walk" else 2 if file == "hurt" else columns
		var cell := texture.get_size() / Vector2(columns, rows)
		for index in range(rows * columns):
			var hd := AtlasTexture.new()
			hd.atlas = texture
			hd.region = Rect2(Vector2(index % columns, floori(float(index) / columns)) * cell, cell)
			# Transparent padding below the cell puts the foot at the sprite origin.
			hd.margin = Rect2(0, 0, 0, cell.y - 200)
			frames.add_frame(animation, hd)
		return
	var frame_indices: Array = indices if not indices.is_empty() else range(int(texture.get_width() / 100))
	for index in frame_indices:
		var frame := AtlasTexture.new()
		frame.atlas = texture
		frame.region = Rect2(index * 100, 0, 100, 100)
		frames.add_frame(animation, frame)

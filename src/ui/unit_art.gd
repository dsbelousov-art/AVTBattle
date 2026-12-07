class_name UnitArt
extends RefCounted

const PROFILES := {
	"guardian": "soldier",
	"archer": "archer",
	"healer": "priest",
	"lancer": "lancer",
	"armored": "armored_orc",
	"bruiser": "orc",
	"dealer": "necromancer",
	"enemy_archer": "skeleton_archer",
	"runner": "werewolf",
	"swarmer": "bat",
	"ravager": "werebear",
	"berserker": "elite_orc",
	"juggernaut": "orc_rider",
	"colossus": "armored_orc",
	"banker": "necromancer",
	"puppeteer": "necromancer",
	"collector": "necromancer",
	"casino_king": "orc_rider"
}

const ASSET_ORDER := [
	"guardian", "archer", "healer", "lancer", "soldier", "knight", "priest", "wizard",
	"swarmer", "runner", "armored", "bruiser", "enemy_archer", "dealer", "ravager",
	"berserker", "juggernaut", "blood", "demon"
]

const LABELS := {
	"guardian": "Рыцарь",
	"archer": "Стрелок",
	"healer": "Знахарь",
	"lancer": "Латник",
	"soldier": "Солдат",
	"knight": "Рыцарь Tiny RPG",
	"priest": "Жрец",
	"wizard": "Маг",
	"swarmer": "Летучая мышь",
	"runner": "Вервольф",
	"armored": "Латный орк",
	"bruiser": "Орк",
	"enemy_archer": "Скелет-лучник",
	"dealer": "Некромант",
	"ravager": "Медведь",
	"berserker": "Элитный орк",
	"juggernaut": "Орк-наездник",
	"blood": "Кровавый воин",
	"demon": "Демон"
}

static var _portraits: Dictionary = {}

static func profile_for(art_id: String) -> String:
	var profile: String = PROFILES.get(art_id, art_id)
	if ResourceLoader.exists("res://assets/tiny_rpg/%s/idle.png" % profile):
		return profile
	if profile == "bat" and ResourceLoader.exists("res://assets/tiny_rpg/bat/flying.png"):
		return profile
	return ""

static func static_texture(art_id: String) -> Texture2D:
	var path := "res://assets/units/%s.png" % art_id
	return load(path) if ResourceLoader.exists(path) else null

static func portrait(art_id: String) -> Texture2D:
	if _portraits.has(art_id):
		return _portraits[art_id]
	var texture := static_texture(art_id)
	if texture == null:
		var profile := profile_for(art_id)
		if profile.is_empty():
			return null
		var path := "res://assets/tiny_rpg/%s/%s.png" % [profile, "flying" if profile == "bat" else "idle"]
		var sheet: Texture2D = load(path)
		var frame := AtlasTexture.new()
		frame.atlas = sheet
		frame.region = Rect2(0, 0, 100, 100)
		texture = frame
	_portraits[art_id] = texture
	return texture

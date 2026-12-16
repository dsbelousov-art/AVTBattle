class_name UnitArt
extends RefCounted

const PROFILES := {
	"guardian": "soldier",
	"archer": "soldier",
	"healer": "priest",
	"lancer": "lancer",
	"armored": "armored_orc",
	"bruiser": "orc",
	"necromancer": "necromancer",
	"enemy_archer": "skeleton_archer",
	"runner": "werewolf",
	"swarmer": "bat",
	"ravager": "werebear",
	"berserker": "elite_orc",
	"juggernaut": "orc_rider",
	"colossus": "armored_orc",
	"dark_priest": "necromancer",
	"puppeteer": "necromancer",
	"collector": "necromancer",
	"orc_king": "orc_rider"
}

const ASSET_PACK_01 := [
	"guardian", "archer", "healer", "lancer", "soldier", "knight", "priest", "wizard",
	"swarmer", "runner", "armored", "bruiser", "enemy_archer", "necromancer", "ravager",
	"berserker", "juggernaut"
]
const ASSET_PACK_02 := [
	"black_knight_a", "black_knight_b", "black_knight_c", "blood", "blood_monster_b",
	"demoness_a", "demoness_b", "demon", "demon_b", "demon_c", "demon_d", "demon_e",
	"eyeball_monster", "flame_golem", "ghostfire", "hellbat", "hellhound", "lava_slime",
	"minotaur", "warlock"
]
const ASSET_ORDER := ASSET_PACK_01 + ASSET_PACK_02
const FLYING_PROFILES := ["bat", "blood_monster_b", "ghostfire", "hellbat"]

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
	"enemy_archer": "Орк-лучник",
	"necromancer": "Некромант",
	"ravager": "Медведь",
	"berserker": "Элитный орк",
	"juggernaut": "Орк-наездник",
	"black_knight_a": "Чёрный рыцарь A",
	"black_knight_b": "Чёрный рыцарь B",
	"black_knight_c": "Чёрный рыцарь C",
	"blood": "Кровавый монстр A",
	"blood_monster_b": "Кровавый монстр B",
	"demoness_a": "Демонесса A",
	"demoness_b": "Демонесса B",
	"demon": "Демон A",
	"demon_b": "Демон B",
	"demon_c": "Демон C",
	"demon_d": "Демон D",
	"demon_e": "Демон E",
	"eyeball_monster": "Глазастый монстр",
	"flame_golem": "Огненный голем",
	"ghostfire": "Призрачный огонь",
	"hellbat": "Адская летучая мышь",
	"hellhound": "Адская гончая",
	"lava_slime": "Лавовый слизень",
	"minotaur": "Минотавр",
	"warlock": "Чернокнижник"
}

static var _portraits: Dictionary = {}
static var _cropped: Dictionary = {}

static func idle_file(profile: String) -> String:
	return "flying" if profile in FLYING_PROFILES else "idle"

static func profile_for(art_id: String) -> String:
	var profile: String = PROFILES.get(art_id, art_id)
	if ResourceLoader.exists("res://assets/tiny_rpg/%s/%s.png" % [profile, idle_file(profile)]):
		return profile
	return ""

static func portrait(art_id: String) -> Texture2D:
	if _portraits.has(art_id):
		return _portraits[art_id]
	var profile := profile_for(art_id)
	if profile.is_empty():
		return null
	var file := idle_file(profile)
	var frame_index := 0
	if art_id == "archer" and profile == "soldier":
		file = "attack03"
		frame_index = 6
	var sheet: Texture2D = load("res://assets/tiny_rpg/%s/%s.png" % [profile, file])
	var texture := AtlasTexture.new()
	texture.atlas = sheet
	texture.region = Rect2(frame_index * 100, 0, 100, 100)
	_portraits[art_id] = crop_transparent(texture)
	return _portraits[art_id]

static func crop_transparent(texture: Texture2D) -> Texture2D:
	if _cropped.has(texture):
		return _cropped[texture]
	var source := texture as AtlasTexture
	if source == null:
		return texture
	var image := texture.get_image()
	if image == null or image.is_empty():
		return texture
	var used := image.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0:
		return texture
	var cropped := AtlasTexture.new()
	cropped.atlas = source.atlas
	cropped.region = Rect2(source.region.position + Vector2(used.position), Vector2(used.size))
	_cropped[texture] = cropped
	return cropped

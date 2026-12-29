extends RefCounted

const Gates = preload("gates.gd")
const ORIGINAL := {"heal_area":"heal", "meteor":"meteor", "wall":"wall"}
const SHEETS := [
	preload("res://assets/strongholds/tarot_elements.png"),
	preload("res://assets/strongholds/tarot_chaos.png")
]
# Уровни одного заклинания различаются подписью и силой эффекта.
const ART := [
	"armor", "burst", "crit", "dome",
	"fire_wall", "freeze_all", "gravity", "haste",
	"healing", "ice", "lightning", "loot_boost",
	"poison", "polymorph", "rage", "revive",
	"shuffle", "summon", "summon_demon", "summon_lancer",
	"summon_necromancer", "xp", ""
]

static func texture(id: String, locked: bool) -> AtlasTexture:
	if locked or ORIGINAL.has(id):
		var face := Gates.texture("back" if locked else ORIGINAL[id])
		# В атласе старых иллюстраций уже есть кант. Используем только рисунок.
		face.region = face.region.grow(-13)
		return face
	var family := id.get_slice("_",0) if id.get_slice("_",1).is_valid_int() else id
	var index := ART.find(family)
	if index < 0:
		return texture("",true)
	var tile := AtlasTexture.new()
	tile.atlas = SHEETS[floori(index/12.0)]
	var cell := tile.atlas.get_size()/Vector2(4,3)
	tile.region = Rect2(Vector2(index%4,floori(index%12/4.0))*cell,cell).grow(-3)
	tile.filter_clip = true
	return tile

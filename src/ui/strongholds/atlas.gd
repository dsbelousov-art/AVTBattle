# Генерируется tools/strongholds/build.py
extends RefCounted

const SHEETS := {
	"crest": {
		"ids": [
			"strongholds"
		],
		"columns": 1,
		"w": 44,
		"h": 52
	},
	"recruits": {
		"ids": [
			"guard",
			"marksman",
			"healer",
			"income",
			"fury"
		],
		"columns": 5,
		"w": 36,
		"h": 36
	},
	"buttons": {
		"ids": [
			"idle",
			"hover",
			"pressed",
			"disabled"
		],
		"columns": 4,
		"w": 163,
		"h": 36
	},
	"materials": {
		"ids": [
			"oak",
			"stone",
			"iron",
			"bronze",
			"wool",
			"letter"
		],
		"columns": 6,
		"w": 98,
		"h": 56
	},
	"icons": {
		"ids": [
			"coins",
			"shield",
			"potion",
			"fire"
		],
		"columns": 4,
		"w": 40,
		"h": 40
	},
	"badges": {
		"ids": [
			"meta_appraiser",
			"meta_barracks_archer",
			"meta_barracks_guardian",
			"meta_barracks_healer",
			"meta_barracks_lancer",
			"meta_column_redraw",
			"meta_extra_muster",
			"meta_forge",
			"meta_generous",
			"meta_guarantee",
			"meta_hospital",
			"meta_insurance",
			"meta_jeweler",
			"meta_mentor",
			"meta_reliquary",
			"meta_second_chance",
			"meta_spell_slots",
			"meta_summon_demon",
			"meta_summon_necromancer",
			"meta_trophies",
			"meta_war_chest",
			"stat_armor",
			"stat_attack_speed_pct",
			"stat_damage_pct",
			"stat_healing_pct",
			"stat_hp_pct",
			"stat_loot_quality",
			"stat_loot_quantity",
			"stat_range_pct",
			"stat_sale_value",
			"stat_speed_pct",
			"resource_gold",
			"resource_treasury",
			"resource_experience",
			"resource_army",
			"resource_wave",
			"rarity_gray",
			"rarity_green",
			"rarity_blue",
			"rarity_purple",
			"rarity_orange"
		],
		"columns": 8,
		"w": 32,
		"h": 32
	},
	"spells": {
		"ids": [
			"armor_1",
			"armor_2",
			"armor_3",
			"burst",
			"crit_1",
			"crit_2",
			"crit_3",
			"dome",
			"fire_wall",
			"freeze_all",
			"gravity",
			"haste_1",
			"haste_2",
			"haste_3",
			"heal_area",
			"healing_2",
			"healing_3",
			"healing_4",
			"ice",
			"lightning",
			"loot_boost",
			"meteor",
			"poison",
			"polymorph",
			"rage",
			"revive_1",
			"revive_2",
			"revive_3",
			"shuffle",
			"summon_3",
			"summon_5",
			"summon_8",
			"summon_demon",
			"summon_lancer",
			"summon_necromancer",
			"wall",
			"xp_2",
			"xp_3",
			"xp_4",
			"locked",
			"empty"
		],
		"columns": 8,
		"w": 84,
		"h": 116
	},
	"panels": {
		"ids": [
			"oak",
			"slate",
			"iron"
		],
		"columns": 3,
		"w": 48,
		"h": 48
	}
}

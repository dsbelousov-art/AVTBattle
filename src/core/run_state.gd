extends Node

var gold: int = 0
var wave: int = 1
var reel: Array = []
var stake: int = 0
var multiplier: int = 1
var spins_left: int = 0
var damage_bonus: float = 0.0
var removals: int = 0
var seed: int = 0
var history: Array = []
var finished: bool = false
var won: bool = false
var run_number: int = 0
var reroll_used: bool = false
var inherited_army: Array = []
var army_roster: Array = []
var final_army: Array = []
var backpack: Array = []
var pending_loot: Array = []
var loot_report: Dictionary = {}
var battle_loot_bonuses: Dictionary = {}
var next_item_uid: int = 1
var legendary_pity: int = 0
var loot_return: String = "result"
var spell_hand: Array = []
var next_spell_uid: int = 1

func start_run(requested_seed: int = 0) -> void:
	var data := BalanceData.get_data()
	gold = int(data["run"]["starting_gold"])
	wave = 1
	reel = data["run"]["starting_reel"].duplicate()
	stake = 0
	multiplier = 1
	spins_left = int(data["run"]["spins_per_wave"])
	damage_bonus = 0.0
	removals = 0
	history = []
	finished = false
	won = false
	run_number = 0
	reroll_used = false
	inherited_army = data["run"]["starting_army"].duplicate()
	army_roster = data["run"]["starting_army"].duplicate()
	final_army = []
	backpack = []
	pending_loot = []
	loot_report = {}
	battle_loot_bonuses = {"quantity": 0.0, "quality": 1.0, "sale": 1.0}
	next_item_uid = 1
	legendary_pity = 0
	loot_return = "result"
	spell_hand = []
	next_spell_uid = 1
	seed = Services.rng().start_run(requested_seed)
	Services.events().gold_changed.emit(gold)
	Services.events().wave_changed.emit(wave)
	Services.events().reel_changed.emit()
	Services.events().bet_changed.emit(stake, multiplier)

func choose_bet(requested_stake: int) -> bool:
	if requested_stake == 0:
		stake = 0
		multiplier = 1
		Services.events().bet_changed.emit(stake, multiplier)
		return true
	var minimum := int(BalanceData.get_data()["bets"][0]["stake"])
	if gold < minimum:
		stake = 0
		multiplier = 1
		Services.events().bet_changed.emit(stake, multiplier)
		return true
	for bet in BalanceData.get_data()["bets"]:
		if int(bet["stake"]) == requested_stake and gold >= requested_stake:
			stake = requested_stake
			multiplier = int(bet["multiplier"])
			gold -= stake
			Services.events().gold_changed.emit(gold)
			Services.events().bet_changed.emit(stake, multiplier)
			return true
	return false

func add_gold(amount: int) -> void:
	gold = maxi(0, gold + amount)
	Services.events().gold_changed.emit(gold)

func next_spin_cost() -> int:
	var costs: Array = BalanceData.get_data()["run"]["spin_costs"]
	var index := int(BalanceData.get_data()["run"]["spins_per_wave"]) - spins_left
	return int(costs[index]) if index >= 0 and index < costs.size() else 0

func pay_spin() -> bool:
	var cost := next_spin_cost()
	if gold < cost:
		return false
	add_gold(-cost)
	return true

func reset_wave() -> void:
	stake = 0
	multiplier = 1
	spins_left = int(BalanceData.get_data()["run"]["spins_per_wave"])
	damage_bonus = 0.0
	reroll_used = false
	Services.events().bet_changed.emit(stake, multiplier)

func record_wave(result: BattleResult, reward_delta: int) -> void:
	history.append({
		"wave": wave,
		"victory": result.victory,
		"duration": result.duration,
		"stake": stake,
		"multiplier": multiplier,
		"gold_after": gold,
		"reward_delta": reward_delta,
		"survivors": result.surviving_allies,
		"enemies_left": result.remaining_enemies,
		"loot_count": pending_loot.size(),
		"equipment_lost": int(loot_report.get("lost", []).size()),
		"reason": result.reason
	})

func should_end_run(victory: bool, _surviving_allies: int) -> bool:
	return not victory

func advance_wave() -> void:
	wave += 1
	reset_wave()
	Services.events().wave_changed.emit(wave)

func normalize_army() -> void:
	for index in range(army_roster.size()):
		if army_roster[index] is String:
			var unit_id: String = army_roster[index]
			army_roster[index] = {
				"id": unit_id,
				"hp": float(BalanceData.ally_data(unit_id)["hp"]),
				"level": 1,
				"experience": 0.0,
				"equipment": {}
			}
		elif army_roster[index] is Dictionary and not army_roster[index].has("equipment"):
			army_roster[index]["equipment"] = {}

func serialize() -> Dictionary:
	return {
		"run_number": run_number,
		"seed": seed,
		"gold": gold,
		"wave": wave,
		"reel": reel.duplicate(),
		"stake": stake,
		"multiplier": multiplier,
		"spins_left": spins_left,
		"reroll_used": reroll_used,
		"damage_bonus": damage_bonus,
		"removals": removals,
		"history": history.duplicate(true),
		"finished": finished,
		"won": won,
		"inherited_army": inherited_army.duplicate(true),
		"army_roster": army_roster.duplicate(true),
		"final_army": final_army.duplicate(true),
		"backpack": backpack.duplicate(true),
		"pending_loot": pending_loot.duplicate(),
		"loot_report": loot_report.duplicate(true),
		"battle_loot_bonuses": battle_loot_bonuses.duplicate(true),
		"next_item_uid": next_item_uid,
		"legendary_pity": legendary_pity,
		"loot_return": loot_return,
		"spell_hand": spell_hand.duplicate(true),
		"next_spell_uid": next_spell_uid
	}

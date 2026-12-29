extends SceneTree

func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	var state := Services.run_state()
	state.start_run(1729)
	var magic := MagicSystem.new(false)
	var ids := ["summon_demon", "summon_necromancer"]
	for i in 100:
		magic.generate_offers()
		for offer in magic.offers:
			assert(offer.spell not in ids)
	state.apply_meta({"upgrades": {"summon_demon": 3, "summon_necromancer": 3}})
	state.gold = 500
	for id in ids:
		for i in 100:
			magic.generate_offers()
			var index := magic.offers.find_custom(func(offer): return offer.spell == id)
			if index >= 0:
				assert(magic.buy_offer(index).success)
				break
	assert(state.spell_hand.size() == 2)
	var battle := BattleSystem.new()
	var point := Vector2(300, 160)
	var ally := UnitInstance.new(UnitData.new("guardian", "ally"), point)
	var enemy := UnitInstance.new(UnitData.new("armored", "enemy"), point)
	var archer := UnitInstance.new(UnitData.new("archer", "ally"), point)
	archer.set_progress(3, 0, 0)
	var fallen := UnitInstance.new(UnitData.new("runner", "enemy"), point)
	fallen.hp = 0
	var boss := UnitInstance.new(UnitData.new("bruiser", "enemy"), point)
	boss.hp = 0
	battle.setup([ally, archer], [enemy, fallen, boss])
	assert(not magic.use_spell(0, battle).success)
	assert(magic.use_spell(0, battle, point).success)
	assert(not magic.use_spell(0, battle, point).success)
	battle._process_spell_effects(0.5)
	assert(battle.allies.size() == 2)
	battle._process_spell_effects(0.5)
	var demon: UnitInstance = battle.allies.back()
	assert(demon.summon_kind == "abyss_demon" and demon.position == point)
	assert(demon.hp == 300 and demon.data.damage == 24)
	assert(ally.hp < ally.data.max_hp and enemy.hp < enemy.data.max_hp)
	assert(magic.use_spell(1, battle, point).success)
	var ghost: UnitInstance = battle.allies[3]
	assert(ghost.summons_made == 2 and ghost.special_cooldown == 2.0)
	assert(archer.body_used and fallen.body_used and not boss.body_used)
	var bow: UnitInstance = battle.allies.filter(func(u): return u.summon_kind == "raised_bow").front()
	assert(bow.level == 3 and bow.position == point)
	bow.hp -= 10
	assert(battle._try_heal(ghost) and bow.hp == bow.data.max_hp - 2)
	assert(battle.cast_spell(MagicSystem.spell_data(ids[1]), point).success)
	assert(battle.allies.back().summons_made == 0)
	assert(ArmySaveSystem.new().snapshot(battle.allies).size() == 1)
	state.meta_revive = 2
	demon.hp = 0
	var report := LootSystem.new().resolve_after_battle(battle.allies, [])
	assert(report.revived == 1 and not demon.is_alive())
	magic.finish_wave()
	assert(state.spell_hand.is_empty())
	print("Summon cards OK")
	quit()

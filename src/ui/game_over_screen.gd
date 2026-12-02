extends Control

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = UITheme.BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 80)
	margin.add_theme_constant_override("margin_right", 80)
	margin.add_theme_constant_override("margin_top", 42)
	margin.add_theme_constant_override("margin_bottom", 42)
	add_child(margin)
	var panel := UITheme.panel(margin)
	var content := VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 18)
	panel.add_child(content)
	var eyebrow := UITheme.label("ЗАБЕГ %d ЗАВЕРШЁН  •  СИД %d" % [RunState.run_number, RunState.seed], 14, UITheme.MUTED)
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(eyebrow)
	var title := UITheme.label("КАЗИНО ПОКОРЕНО" if RunState.won else "ЗАБЕГ ПРОИГРАН", 38, UITheme.GOLD if RunState.won else UITheme.RED)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(title)
	var summary := UITheme.label("Волна: %d / 10   •   Золото: %d   •   Лента: %d   •   В следующий забег: %d бойцов" % [RunState.wave, RunState.gold, RunState.reel.size(), RunState.final_army.size()], 18)
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(summary)
	var table := GridContainer.new()
	table.columns = 5
	table.add_theme_constant_override("h_separation", 28)
	table.add_theme_constant_override("v_separation", 8)
	content.add_child(table)
	for heading in ["ВОЛНА", "ИСХОД", "СТАВКА", "ВРЕМЯ", "ЗОЛОТО"]:
		table.add_child(UITheme.label(heading, 12, UITheme.MUTED))
	for entry in RunState.history:
		table.add_child(UITheme.label(str(entry["wave"]), 14))
		table.add_child(UITheme.label("Победа" if entry["victory"] else "Поражение", 14, UITheme.GREEN if entry["victory"] else UITheme.RED))
		table.add_child(UITheme.label("%d  ×%d" % [entry["stake"], entry["multiplier"]], 14))
		table.add_child(UITheme.label("%.1f сек" % entry["duration"], 14))
		table.add_child(UITheme.label(str(entry["gold_after"]), 14, UITheme.GOLD))
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	content.add_child(buttons)
	var again := UITheme.button("", UITheme.GREEN)
	if RunState.won:
		again.text = "НОВАЯ КАМПАНИЯ" if RunState.run_number >= int(BalanceData.get_data()["campaign"]["max_runs"]) else "СЛЕДУЮЩИЙ ЗАБЕГ"
	else:
		again.text = "НОВАЯ ПОПЫТКА"
	again.custom_minimum_size = Vector2(260, 54)
	again.pressed.connect(func() -> void: GameState.start_new_run())
	buttons.add_child(again)
	var same_seed := UITheme.button("ПОВТОРИТЬ СИД", UITheme.BLUE)
	same_seed.custom_minimum_size = Vector2(240, 54)
	same_seed.pressed.connect(func() -> void: GameState.start_new_run(RunState.seed))
	buttons.add_child(same_seed)

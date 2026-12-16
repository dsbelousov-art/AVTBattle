extends Control

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()

func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = UITheme.BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 64)
	margin.add_theme_constant_override("margin_right", 64)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_bottom", 30)
	add_child(margin)
	var panel := UITheme.panel(margin)
	var content := VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 14)
	panel.add_child(content)

	var meta := GameState.meta_save.load_meta()
	var eyebrow := UITheme.label("КАМПАНИЯ ЗАВЕРШЕНА  •  СИД %d" % RunState.seed, 14, UITheme.MUTED)
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(eyebrow)
	var title := UITheme.label("КАМПАНИЯ ПРОЙДЕНА" if RunState.won else "ПОХОД ПРЕРВАН", 38, UITheme.GOLD if RunState.won else UITheme.RED)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(title)

	var summary := UITheme.label(
		"Дошёл до волны: %d / %d   •   Побед: %d   •   Время: %s   •   В казну: %d" % [
			RunState.wave, BalanceData.campaign_waves(), RunState.history.filter(func(entry: Dictionary) -> bool: return bool(entry.get("victory", false))).size(), _format_duration(RunState.campaign_elapsed_seconds()), RunState.treasury_earned
		], 18)
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(summary)

	var treasury_panel := PanelContainer.new()
	treasury_panel.add_theme_stylebox_override("panel", UITheme.style(UITheme.PANEL_LIGHT, UITheme.GOLD, 12))
	treasury_panel.custom_minimum_size.x = 640
	content.add_child(treasury_panel)
	var treasury_box := VBoxContainer.new()
	treasury_box.add_theme_constant_override("separation", 4)
	treasury_panel.add_child(treasury_box)
	var treasury_title := UITheme.label("КАЗНА ОТРЯДА", 13, UITheme.MUTED)
	treasury_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	treasury_box.add_child(treasury_title)
	var treasury_value := UITheme.label("%d ЗОЛОТА" % int(meta["treasury"]), 30, UITheme.GOLD)
	treasury_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	treasury_box.add_child(treasury_value)
	var treasury_hint := UITheme.label(
		"Зачислено за кампанию: +%d   •   Кампаний: %d   •   Побед: %d   •   Лучшая волна: %d" % [
			RunState.treasury_earned, int(meta["campaigns"]), int(meta["wins"]), int(meta["best_wave"])
		], 12, UITheme.MUTED)
	treasury_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	treasury_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	treasury_box.add_child(treasury_hint)

	var table := GridContainer.new()
	table.columns = 6
	table.add_theme_constant_override("h_separation", 28)
	table.add_theme_constant_override("v_separation", 6)
	content.add_child(table)
	for heading in ["ВОЛНА", "СЛОЖНОСТЬ", "ИСХОД", "НАГРАДА", "ВРЕМЯ", "ЗОЛОТО"]:
		table.add_child(UITheme.label(heading, 12, UITheme.MUTED))
	for entry in RunState.history:
		table.add_child(UITheme.label(str(entry["wave"]), 14))
		table.add_child(UITheme.label(entry.get("difficulty", "Обычная"), 14))
		table.add_child(UITheme.label("Победа" if entry["victory"] else "Поражение", 14, UITheme.GREEN if entry["victory"] else UITheme.RED))
		table.add_child(UITheme.label(str(entry.get("reward_delta", 0)), 14))
		table.add_child(UITheme.label("%.1f сек" % entry["duration"], 14))
		table.add_child(UITheme.label(str(entry["gold_after"]), 14, UITheme.GOLD))

	var upgrades := UITheme.label("Постоянные улучшения: %s" % _upgrade_summary(meta), 13, UITheme.MUTED)
	upgrades.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	upgrades.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(upgrades)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	content.add_child(buttons)
	var treasury_button := UITheme.button("КАЗНА И УЛУЧШЕНИЯ", UITheme.GOLD)
	treasury_button.custom_minimum_size = Vector2(250, 56)
	treasury_button.pressed.connect(func() -> void: GameState.show_meta())
	buttons.add_child(treasury_button)
	var again := UITheme.button("НОВАЯ КАМПАНИЯ", UITheme.GREEN)
	again.custom_minimum_size = Vector2(240, 56)
	again.pressed.connect(func() -> void: GameState.start_new_run())
	buttons.add_child(again)
	var same_seed := UITheme.button("ПОВТОРИТЬ СИД", UITheme.BLUE)
	same_seed.custom_minimum_size = Vector2(210, 56)
	same_seed.pressed.connect(func() -> void: GameState.start_new_run(RunState.seed))
	buttons.add_child(same_seed)

func _format_duration(seconds: float) -> String:
	var total := maxi(0, roundi(seconds))
	var minutes := total / 60
	var rest := total % 60
	if minutes <= 0:
		return "%d сек" % rest
	return "%d мин %02d сек" % [minutes, rest]

func _upgrade_summary(meta: Dictionary) -> String:
	var parts: Array = []
	for upgrade_id in BalanceData.get_data().get("meta", {}).get("upgrades", {}):
		var level := int(meta.get("upgrades", {}).get(upgrade_id, 0))
		if level <= 0:
			continue
		var definition := BalanceData.meta_upgrade(upgrade_id)
		parts.append("%s %d/%d" % [str(definition.get("name", upgrade_id)), level, int(definition.get("max_level", 0))])
	return "  •  ".join(parts) if not parts.is_empty() else "пока нет — золото из казны можно вложить в уровень юнитов, призывы, слоты заклинаний, золотые карты и предметы"

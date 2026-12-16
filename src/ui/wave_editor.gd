class_name WaveEditor
extends Window

signal composition_changed

var wave: int = 1
var run_number: int = 1
var _waves := WaveSystem.new()
var _counts: Dictionary = {}
var _baseline: Dictionary = {}
var _rows: VBoxContainer
var _history: HBoxContainer
var _comment: TextEdit
var _status: Label
var _dirty: bool = false
var _extra: int = 0

func _ready() -> void:
	title = "Состав волны %d" % wave
	exclusive = true
	close_requested.connect(_close)
	_counts = BalanceData.wave_data(wave)["enemies"].duplicate(true)
	_baseline = BalanceData.wave_snapshot(wave)
	var scaling: Dictionary = BalanceData.get_data()["run_scaling"]
	_extra = mini(int(scaling["max_extra_enemies"]), (maxi(1, run_number) - 1) * int(scaling["extra_enemies_per_run"]))
	_build()
	_refresh_rows()
	_refresh_history()

func _build() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	add_child(margin)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	margin.add_child(page)
	page.add_child(UITheme.label("ВРАГИ НА ВОЛНЕ %d" % wave, 24, UITheme.GOLD))
	var hint := "Кнопки + и − сразу меняют поле боя и сохраняют состав. Редактор доступен до первого призыва."
	if _extra > 0:
		hint += " В этом забеге к каждому ненулевому типу добавляется %d врагов; ниже показаны базовые и итоговые числа." % _extra
	var subtitle := UITheme.label(hint, 13, UITheme.MUTED)
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(subtitle)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 5)
	scroll.add_child(_rows)
	page.add_child(UITheme.label("КОММЕНТАРИЙ К КОНФИГУРАЦИИ", 13, UITheme.GOLD))
	_comment = TextEdit.new()
	_comment.text = str(BalanceData.wave_data(wave).get("comment", ""))
	_comment.placeholder_text = "Например: проверить более плотный первый бой…"
	_comment.custom_minimum_size.y = 74
	_comment.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_comment.text_changed.connect(func() -> void:
		_dirty = true
		_status.text = "Комментарий ещё не сохранён"
	)
	page.add_child(_comment)
	page.add_child(UITheme.label("ПРЕДЫДУЩИЕ КОНФИГУРАЦИИ  •  наведите, чтобы прочитать комментарий; нажмите для отката", 12, UITheme.MUTED))
	_history = HBoxContainer.new()
	_history.add_theme_constant_override("separation", 7)
	page.add_child(_history)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	page.add_child(footer)
	var save := UITheme.button("СОХРАНИТЬ", UITheme.BLUE)
	save.pressed.connect(_save)
	footer.add_child(save)
	_status = UITheme.label("Состав сохраняется автоматически", 13, UITheme.MUTED)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_child(_status)
	var close := UITheme.button("ЗАКРЫТЬ", UITheme.GOLD)
	close.pressed.connect(_close)
	footer.add_child(close)

func _refresh_rows() -> void:
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	var total: int = 0
	for unit_id in BalanceData.get_data()["enemies"]:
		var count := int(_counts.get(unit_id, 0))
		if count > 0:
			total += count + _extra
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_rows.add_child(row)
		var resolved := _waves.resolved_enemy_id(str(unit_id), wave, run_number)
		var enemy_name := str(BalanceData.enemy_data(resolved).get("name", resolved))
		var label := UITheme.label(enemy_name, 15, UITheme.TEXT if count > 0 else UITheme.MUTED)
		label.custom_minimum_size.x = 245
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.tooltip_text = str(unit_id) if resolved == str(unit_id) else "%s → %s" % [unit_id, resolved]
		row.add_child(label)
		var minus := UITheme.button("−", UITheme.RED)
		minus.custom_minimum_size = Vector2(48, 38)
		minus.disabled = count <= 0
		minus.pressed.connect(_change_count.bind(str(unit_id), -1))
		row.add_child(minus)
		var count_label := UITheme.label(str(count), 18, UITheme.GOLD if count > 0 else UITheme.MUTED)
		count_label.custom_minimum_size.x = 52
		count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(count_label)
		var plus := UITheme.button("+", UITheme.GREEN)
		plus.custom_minimum_size = Vector2(48, 38)
		plus.pressed.connect(_change_count.bind(str(unit_id), 1))
		row.add_child(plus)
		var actual := UITheme.label("на поле: %d" % (count + _extra) if count > 0 else "не участвует", 12, UITheme.MUTED)
		actual.custom_minimum_size.x = 100
		row.add_child(actual)
	_status.text = "Всего врагов на поле: %d" % total

func _change_count(unit_id: String, delta: int) -> void:
	var count := maxi(0, int(_counts.get(unit_id, 0)) + delta)
	if count == 0:
		_counts.erase(unit_id)
	else:
		_counts[unit_id] = count
	_dirty = true
	var saved := _commit()
	composition_changed.emit()
	_refresh_rows()
	if not saved:
		_status.text = "Не удалось сохранить data/balance.json"

func _refresh_history() -> void:
	for child in _history.get_children():
		_history.remove_child(child)
		child.queue_free()
	var history := BalanceData.wave_history(wave)
	if history.is_empty():
		_history.add_child(UITheme.label("Пока нет сохранённых предыдущих версий", 13, UITheme.MUTED))
		return
	for index in range(history.size()):
		var entry: Dictionary = history[index]
		var button := UITheme.button("← %d" % (index + 1), UITheme.BLUE)
		button.custom_minimum_size = Vector2(74, 38)
		var comment := str(entry.get("comment", "")).strip_edges()
		if comment.is_empty():
			comment = "Без комментария"
		var composition: Array = []
		for unit_id in entry.get("enemies", {}):
			composition.append("%s ×%d" % [BalanceData.enemy_data(str(unit_id)).get("name", unit_id), int(entry["enemies"][unit_id])])
		button.tooltip_text = "%s\n%s\n\nНажмите, чтобы восстановить:\n%s" % [str(entry.get("saved_at", "Предыдущая версия")), comment, ", ".join(composition)]
		button.pressed.connect(_restore.bind(index))
		_history.add_child(button)

func _commit() -> bool:
	var previous := _baseline if not _baseline.is_empty() else {}
	if not BalanceData.save_wave_configuration(wave, _counts, _comment.text, previous):
		_status.text = "Не удалось сохранить data/balance.json"
		return false
	_baseline.clear()
	_dirty = false
	_refresh_history()
	return true

func _save() -> void:
	if _dirty and not _commit():
		return
	_status.text = "Конфигурация и комментарий сохранены"

func _restore(index: int) -> void:
	if not BalanceData.restore_wave_configuration(wave, index):
		return
	_counts = BalanceData.wave_data(wave)["enemies"].duplicate(true)
	_comment.text = str(BalanceData.wave_data(wave).get("comment", ""))
	_baseline = BalanceData.wave_snapshot(wave)
	_dirty = false
	composition_changed.emit()
	_refresh_rows()
	_refresh_history()
	_status.text = "Предыдущая конфигурация восстановлена"

func _close() -> void:
	if _dirty and not _commit():
		return
	hide()
	queue_free()

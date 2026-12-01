extends "res://scripts/base_game.gd"
## LIMBO 10K: цель 1.01x–10 000x, мгновенный бросок с прозрачным шансом 99% / target.

var target_input: LineEdit
var target_slider: HSlider
var odds_label: Label
var result_label: Label
var target_multiplier := 2.0


func _configure() -> void:
	title_text = "LIMBO 10K"


func build_field(f: Control) -> void:
	var panel := VBoxContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.anchor_left = 0.12
	panel.anchor_right = 0.88
	panel.anchor_top = 0.22
	panel.anchor_bottom = 0.82
	panel.add_theme_constant_override("separation", 10)
	f.add_child(panel)
	panel.add_child(UI.label("ЦЕЛЕВОЙ МНОЖИТЕЛЬ", 11, GameState.pal()["accent"]))
	target_input = LineEdit.new()
	target_input.text = "2.00"
	target_input.placeholder_text = "1.01 – 10000"
	target_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	target_input.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
	target_input.add_theme_font_size_override("font_size", 20)
	target_input.text_submitted.connect(_on_target_text)
	panel.add_child(target_input)
	target_slider = HSlider.new()
	target_slider.min_value = 0.0
	target_slider.max_value = 1000.0
	target_slider.step = 1.0
	target_slider.value = _target_to_slider(target_multiplier)
	target_slider.value_changed.connect(_on_slider_changed)
	panel.add_child(target_slider)
	odds_label = UI.label("Шанс: 49.50% · RTP: 99%", 11, Color(0.45, 1, 0.8))
	panel.add_child(odds_label)
	result_label = UI.label("ОЖИДАНИЕ", 22, Color(1, 0.85, 0.3))
	panel.add_child(result_label)
	add_action("ПРОВЕРИТЬ", on_spin)
	_update_preview()


func _parse_target() -> void:
	var raw := target_input.text.strip_edges().replace(",", ".")
	if raw.is_valid_float():
		target_multiplier = clampf(raw.to_float(), 1.01, 10000.0)
	else:
		target_multiplier = clampf(target_multiplier, 1.01, 10000.0)
	target_slider.set_value_no_signal(_target_to_slider(target_multiplier))
	target_input.text = "%.2f" % target_multiplier
	_update_preview()


func _on_target_text(_value: String) -> void:
	_parse_target()


func _target_to_slider(target: float) -> float:
	var normalized := log(maxf(1.01, target) / 1.01) / log(10000.0 / 1.01)
	return clampf(normalized * 1000.0, 0.0, 1000.0)


func _slider_to_target(value: float) -> float:
	var normalized := clampf(value / 1000.0, 0.0, 1.0)
	return 1.01 * pow(10000.0 / 1.01, normalized)


func _on_slider_changed(value: float) -> void:
	target_multiplier = clampf(_slider_to_target(value), 1.01, 10000.0)
	target_input.text = "%.2f" % target_multiplier
	_update_preview()


func _update_preview() -> void:
	if odds_label == null:
		return
	var chance := 99.0 / target_multiplier
	var potential := GameState.money_round(bet * target_multiplier)
	odds_label.text = "ШАНС %.4f%% · ВЫПЛАТА %s" % [chance, GameState.fmt(potential)]


func on_spin() -> void:
	if busy:
		return
	_parse_target()
	if not take_bet():
		return
	var roll := randf()
	var crash_point := 0.99 / maxf(0.000001, roll)
	result_label.text = "%.2fx" % crash_point
	if crash_point >= target_multiplier:
		result_label.add_theme_color_override("font_color", Color(0.4, 1, 0.65))
		Sfx.sfx("win")
		pay(maxf(1.0, GameState.money_round(bet * target_multiplier)), "LIMBO x%.2f" % target_multiplier)
	else:
		result_label.add_theme_color_override("font_color", Color(1, 0.3, 0.35))
		lose_fx("Не пробил %.2fx" % target_multiplier)
	end_round()
	_update_preview()

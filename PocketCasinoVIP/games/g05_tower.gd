extends "res://scripts/base_game.gd"
## DRAGON TOWER: десять этажей, скрытые безопасные двери и возможность забрать выигрыш.

var floor_index := 0
var multiplier := 1.0
var run_active := false
var safe_doors: Array = []
var floor_label: Label
var floor_strip: HBoxContainer
var door_row: HBoxContainer
var door_buttons: Array = []
var cashout_button: Button


func _configure() -> void:
	title_text = "DRAGON TOWER"


func build_field(f: Control) -> void:
	var layout := VBoxContainer.new()
	layout.set_anchors_preset(Control.PRESET_FULL_RECT)
	layout.offset_top = 8
	layout.offset_bottom = -4
	layout.add_theme_constant_override("separation", 8)
	f.add_child(layout)
	floor_label = UI.label("ЭТАЖ 0/10 · x1.00", 15, Color(1, 0.84, 0.3))
	layout.add_child(floor_label)
	var hint := UI.label("Первые этажи проще. Выше — только одна верная дверь.", 9, Color(0.75, 0.82, 0.95))
	layout.add_child(hint)
	floor_strip = HBoxContainer.new()
	floor_strip.alignment = BoxContainer.ALIGNMENT_CENTER
	floor_strip.add_theme_constant_override("separation", 2)
	layout.add_child(floor_strip)
	for index in range(10):
		var mark := UI.label("·", 15, Color(0.35, 0.4, 0.5))
		mark.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		floor_strip.add_child(mark)
	door_row = HBoxContainer.new()
	door_row.alignment = BoxContainer.ALIGNMENT_CENTER
	door_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	door_row.add_theme_constant_override("separation", 5)
	layout.add_child(door_row)
	for index in range(3):
		var door := UI.button("ДВЕРЬ\n%d" % (index + 1), Color(0.3, 0.16, 0.08), 12)
		door.custom_minimum_size = Vector2(0, 76)
		door.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		door.size_flags_vertical = Control.SIZE_EXPAND_FILL
		door.pressed.connect(_choose_door.bind(index))
		door_row.add_child(door)
		door_buttons.append(door)
	cashout_button = add_action("ЗАБРАТЬ x1.00", _cash_out, Color(0.12, 0.48, 0.25))
	cashout_button.disabled = true
	_update_tower_ui()


func _roll_safe_doors() -> void:
	safe_doors.clear()
	var safe_count := 2 if floor_index < 3 else 1
	var indices: Array = [0, 1, 2]
	indices.shuffle()
	for i in range(safe_count):
		safe_doors.append(int(indices[i]))


func _start_climb() -> bool:
	if run_active:
		return true
	if not take_bet():
		return false
	run_active = true
	floor_index = 0
	multiplier = 1.0
	_roll_safe_doors()
	cashout_button.disabled = true
	_update_tower_ui()
	return true


func _choose_door(door_index: int) -> void:
	if busy and not run_active:
		return
	if not _start_climb():
		return
	for button in door_buttons:
		button.disabled = true
	await wait(0.18)
	if not safe_doors.has(door_index):
		door_buttons[door_index].text = "ДРАКОН\n🔥"
		door_buttons[door_index].add_theme_stylebox_override("normal", UI.box(Color(0.55, 0.05, 0.06), 9, Color(1, 0.25, 0.1), 2))
		lose_fx("Дракон сжёг ставку на этаже %d" % (floor_index + 1))
		await wait(0.8)
		_finish_climb(false)
		return
	floor_index += 1
	cashout_button.disabled = false
	multiplier *= 1.18 + float(floor_index) * 0.045
	door_buttons[door_index].text = "ПРОЙДЕНО\n✓"
	door_buttons[door_index].add_theme_stylebox_override("normal", UI.box(Color(0.08, 0.4, 0.22), 9, Color(0.3, 1, 0.65), 2))
	Sfx.sfx("levelup")
	Fx.burst(door_buttons[door_index].global_position + door_buttons[door_index].size * 0.5, Color(1, 0.8, 0.25), 18, 140.0, 0.6)
	_update_tower_ui()
	if floor_index >= 10:
		pay(maxf(1.0, GameState.money_round(bet * multiplier)), "10 ЭТАЖЕЙ · x%.2f" % multiplier)
		await wait(0.8)
		_finish_climb(true)
		return
	_roll_safe_doors()
	for button in door_buttons:
		button.disabled = false


func _cash_out() -> void:
	if not run_active or floor_index <= 0:
		return
	pay(maxf(1.0, GameState.money_round(bet * multiplier)), "ЗАБРАНО · x%.2f" % multiplier)
	_finish_climb(true)


func _finish_climb(_won: bool) -> void:
	run_active = false
	cashout_button.disabled = true
	for button in door_buttons:
		button.disabled = false
		button.text = "ДВЕРЬ\n%d" % (door_buttons.find(button) + 1)
		button.add_theme_stylebox_override("normal", UI.box(Color(0.3, 0.16, 0.08), 9, GameState.pal()["accent"], 1))
	end_round()
	floor_index = 0
	multiplier = 1.0
	_update_tower_ui()


func _update_tower_ui() -> void:
	if floor_label != null:
		floor_label.text = "ЭТАЖ %d/10 · x%.2f" % [floor_index, multiplier]
	if floor_strip != null:
		for index in range(floor_strip.get_child_count()):
			var marker: Label = floor_strip.get_child(index) as Label
			marker.text = "◆" if index < floor_index else "·"
			marker.add_theme_color_override("font_color", Color(1, 0.82, 0.25) if index < floor_index else Color(0.35, 0.4, 0.5))
	if cashout_button != null:
		cashout_button.text = "ЗАБРАТЬ x%.2f" % multiplier

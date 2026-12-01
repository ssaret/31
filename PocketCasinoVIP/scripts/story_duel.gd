extends Control
## Сюжетные дуэли: карточная проверка Вайолет и костяной турнир Барона.
## Соперник может жульничать; игрок получает короткое окно, чтобы разоблачить подмену.

const UI := preload("res://scripts/ui_kit.gd")
const SafeScript := preload("res://scripts/SafeAreaAdapter.gd")
const PortraitScript := preload("res://scripts/portrait.gd")
const CardView := preload("res://scripts/card_view.gd")
const Cards := preload("res://scripts/cards.gd")

var kind := 2
var need := 2
var p_wins := 0
var o_wins := 0
var round_number := 0
var portrait: Control
var score: Label
var res_lbl: Label
var status_lbl: Label
var deal_btn: Button
var accuse_btn: Button
var card_row: HBoxContainer
var cheated := false
var window_open := false
var accused := false
var busy := false


func _ready() -> void:
	kind = 2 if GameState.duel_level == 2 else 3
	need = 2 if kind == 2 else 3
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var location_style := int(GameState.lvl()["style"])
	add_child(UI.make_bg(location_style, 2))
	add_child(UI.make_atmosphere(location_style, 2))
	var safe: Control = SafeScript.new()
	add_child(safe)
	var layout := VBoxContainer.new()
	layout.set_anchors_preset(Control.PRESET_FULL_RECT)
	layout.add_theme_constant_override("separation", 2)
	safe.add_child(layout)

	var chapter := "ПРОВЕРКА ВАЙОЛЕТ · КОЛОДА" if kind == 2 else "ТУРНИР БАРОНА · КОСТИ"
	layout.add_child(UI.label(chapter, 9, GameState.pal()["accent"]))
	portrait = PortraitScript.new()
	portrait.who = "violet" if kind == 2 else "baron"
	portrait.custom_minimum_size = Vector2(0, 66)
	portrait.size_flags_vertical = Control.SIZE_EXPAND_FILL
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(portrait)
	score = UI.label("", 13, GameState.pal()["accent"])
	layout.add_child(score)
	status_lbl = UI.label("РАУНД 0", 9, Color(0.82, 0.82, 0.82))
	layout.add_child(status_lbl)
	card_row = HBoxContainer.new()
	card_row.alignment = BoxContainer.ALIGNMENT_CENTER
	card_row.add_theme_constant_override("separation", 20)
	card_row.custom_minimum_size = Vector2(0, 68)
	layout.add_child(card_row)
	res_lbl = UI.label("", 11, Color(1, 0.95, 0.72))
	res_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	res_lbl.custom_minimum_size = Vector2(0, 40)
	layout.add_child(res_lbl)

	var button_margin := MarginContainer.new()
	button_margin.add_to_group("safe_bar")
	layout.add_child(button_margin)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 4)
	button_margin.add_child(buttons)
	var back := UI.button("НАЗАД", Color(0.25, 0.25, 0.3), 9)
	back.custom_minimum_size = Vector2(52, 32)
	back.pressed.connect(_back)
	buttons.add_child(back)
	deal_btn = UI.button("СДАТЬ" if kind == 2 else "БРОСИТЬ", Color(0.1, 0.5, 0.2), 11)
	deal_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deal_btn.pressed.connect(_round)
	buttons.add_child(deal_btn)
	accuse_btn = UI.button("ШУЛЕР!", Color(0.75, 0.1, 0.1), 9)
	accuse_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	accuse_btn.disabled = true
	accuse_btn.pressed.connect(_accuse)
	buttons.add_child(accuse_btn)

	_upd_score()
	res_lbl.text = "Победи %d раунда. Если соперник подменит результат — жми «ШУЛЕР!»" % need


func _upd_score() -> void:
	score.text = "ТЫ  %d  :  %d  СОПЕРНИК" % [p_wins, o_wins]
	status_lbl.text = "РАУНД %d · ДО %d ПОБЕД" % [round_number, need]


func _roll() -> int:
	if kind == 2:
		return randi_range(2, 14)
	return randi_range(2, 12)


func _txt(value: int) -> String:
	if kind == 2:
		return Cards.rank_name(1 if value == 14 else value)
	return str(value)


func _round() -> void:
	if busy or p_wins >= need or o_wins >= need:
		return
	busy = true
	deal_btn.disabled = true
	accuse_btn.disabled = true
	accused = false
	cheated = false
	window_open = false
	round_number += 1
	var player_value := _roll()
	var opponent_value := _roll()
	var cap := 14 if kind == 2 else 12
	# Подмена возможна только когда исходный результат соперника проигрывает.
	if opponent_value < player_value and player_value < cap and randf() < 0.32:
		opponent_value = mini(cap, player_value + randi_range(1, 2))
		cheated = true

	for child in card_row.get_children():
		child.queue_free()
	card_row.add_child(_value_view(player_value, "ТЫ"))
	card_row.add_child(_value_view(opponent_value, "СОПЕРНИК"))
	Sfx.sfx("card")
	res_lbl.text = "Твой результат: %s\nЕго результат: %s" % [_txt(player_value), _txt(opponent_value)]
	if cheated:
		portrait.flash = 0.22
	await get_tree().create_timer(0.75).timeout
	if not is_inside_tree():
		return

	if player_value == opponent_value:
		res_lbl.text += "\nНичья. Банк не меняется — новая сдача."
		Sfx.sfx("tick")
		await get_tree().create_timer(0.85).timeout
		if not is_inside_tree():
			return
		_busy_reset()
		return

	if opponent_value < player_value:
		p_wins += 1
		res_lbl.text += "\nРаунд за тобой. Не сбавляй темп."
		Sfx.sfx("win")
		Fx.burst(get_viewport_rect().size * 0.5, Color(1, 0.85, 0.3), 18, 170.0)
	else:
		window_open = true
		accuse_btn.disabled = false
		res_lbl.text += "\nОн забирает раунд. Заметил подмену? У тебя 3 секунды."
		Sfx.sfx("lose")
		for seconds_left in range(3, 0, -1):
			if accused or not is_inside_tree():
				break
			res_lbl.text = "Твой результат: %s · Его: %s\nПОДОЗРЕНИЕ: %d сек." % [_txt(player_value), _txt(opponent_value), seconds_left]
			await get_tree().create_timer(1.0).timeout
		if not is_inside_tree():
			return
		window_open = false
		accuse_btn.disabled = true
		if accused and cheated:
			p_wins += 1
			res_lbl.text = "ШУЛЕР ПОЙМАН. Подмена записана. Раунд твой!"
			portrait.flash = 0.5
			Sfx.sfx("bigwin")
			Fx.vibrate(180)
		elif accused:
			o_wins += 1
			res_lbl.text = "ЛОЖНОЕ ОБВИНЕНИЕ. Он играл честно. Раунд сопернику."
			Sfx.sfx("lose")
		else:
			o_wins += 1
			res_lbl.text = "Ты промолчал. Соперник забирает раунд."
			Sfx.sfx("lose")

	_upd_score()
	await get_tree().create_timer(1.0).timeout
	if not is_inside_tree():
		return
	if p_wins >= need:
		_end(true)
	elif o_wins >= need:
		_end(false)
	else:
		_busy_reset()


func _busy_reset() -> void:
	busy = false
	deal_btn.disabled = false
	accuse_btn.disabled = true
	_upd_score()


func _value_view(value: int, who: String) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	if kind == 2:
		var card: Control = CardView.new()
		card.custom_minimum_size = Vector2(44, 60)
		card.setup(1 if value == 14 else value, randi() % 4, true)
		column.add_child(card)
	else:
		var dice_label := UI.label(str(value), 34, Color(1, 0.9, 0.4))
		dice_label.custom_minimum_size = Vector2(60, 58)
		column.add_child(dice_label)
	column.add_child(UI.label(who, 9))
	return column


func _accuse() -> void:
	if window_open and not accused:
		accused = true
		accuse_btn.disabled = true
		res_lbl.text = "ОБВИНЕНИЕ ЗАФИКСИРОВАНО. Проверяем запись..."


func _end(player_won: bool) -> void:
	busy = true
	deal_btn.disabled = true
	accuse_btn.disabled = true
	if player_won:
		GameState.flags["duel%d" % kind] = true
		GameState.pending_story = "duel%d_win" % kind
	else:
		GameState.pending_story = "duel%d_lose" % kind
	GameState.save_game()
	get_tree().change_scene_to_file("res://scenes/story.tscn")


func _back() -> void:
	if busy and window_open:
		return
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()

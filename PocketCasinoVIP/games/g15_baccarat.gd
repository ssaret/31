extends "res://scripts/base_game.gd"
## 15. Баккара: ставка на Игрока (x2), Банкира (x1.95) или Ничью (x9), полные правила третьей карты.

var deck: Array = []
var ph: Array = []
var bh: Array = []
var pv: Array = []
var bv: Array = []
var p_row: Control
var b_row: Control
var p_label: Label
var b_label: Label
var cw := 44.0
var ch := 62.0


func _configure() -> void:
	title_text = "Баккара"


func build_field(f: Control) -> void:
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_top = 14
	vb.add_theme_constant_override("separation", 2)
	f.add_child(vb)
	p_label = UI.label("Игрок", 11, Color(0.6, 0.85, 1))
	vb.add_child(p_label)
	p_row = Control.new()
	p_row.custom_minimum_size = Vector2(0, ch)
	vb.add_child(p_row)
	b_label = UI.label("Банкир", 11, Color(1, 0.7, 0.6))
	vb.add_child(b_label)
	b_row = Control.new()
	b_row.custom_minimum_size = Vector2(0, ch)
	vb.add_child(b_row)
	_idle()


func _idle() -> void:
	clear_actions()
	add_action("Игрок x2", func(): _play(0), Color(0.1, 0.3, 0.6))
	add_action("Банкир x1.95", func(): _play(1), Color(0.6, 0.15, 0.15))
	add_action("Ничья x9", func(): _play(2), Color(0.1, 0.45, 0.2))


func _pts(r: int) -> int:
	return 0 if r >= 10 else r


func _total(h: Array) -> int:
	var t := 0
	for c in h:
		t += _pts(c.x)
	return t % 10


func _give(h: Array, views: Array, row: Control) -> int:
	var c: Vector2i = deck.pop_back()
	h.append(c)
	var v := make_card(c.x, c.y, true, cw, ch)
	row.add_child(v)
	views.append(v)
	layout_cards(row, views, cw, ch, true)
	Sfx.sfx("card")
	p_label.text = "Игрок: %d" % _total(ph) if not ph.is_empty() else "Игрок"
	b_label.text = "Банкир: %d" % _total(bh) if not bh.is_empty() else "Банкир"
	return _pts(c.x)


func _play(choice: int) -> void:
	if busy or not take_bet():
		return
	for v in pv + bv:
		v.queue_free()
	pv.clear()
	bv.clear()
	ph.clear()
	bh.clear()
	deck = Cards.new_deck()
	clear_actions()
	_give(ph, pv, p_row)
	await wait(0.3)
	_give(bh, bv, b_row)
	await wait(0.3)
	_give(ph, pv, p_row)
	await wait(0.3)
	_give(bh, bv, b_row)
	await wait(0.5)
	var pt := _total(ph)
	var bt := _total(bh)
	if pt < 8 and bt < 8:
		var p3 := -1
		if pt <= 5:
			p3 = _give(ph, pv, p_row)
			await wait(0.5)
		var banker_draws := false
		if p3 == -1:
			banker_draws = bt <= 5
		else:
			match bt:
				0, 1, 2: banker_draws = true
				3: banker_draws = p3 != 8
				4: banker_draws = p3 >= 2 and p3 <= 7
				5: banker_draws = p3 >= 4 and p3 <= 7
				6: banker_draws = p3 == 6 or p3 == 7
				_: banker_draws = false
		if banker_draws:
			_give(bh, bv, b_row)
			await wait(0.5)
	pt = _total(ph)
	bt = _total(bh)
	var winner := 2 if pt == bt else (0 if pt > bt else 1)
	toast("Игрок %d : Банкир %d" % [pt, bt], Color(1, 0.95, 0.6))
	await wait(0.4)
	if winner == choice:
		var mult := 2.0 if choice == 0 else (1.95 if choice == 1 else 9.0)
		pay(GameState.money_round(bet * mult), "x%s" % str(mult))
	elif winner == 2:
		GameState.add_balance(bet)
		toast("Ничья: ставка возвращена")
	else:
		lose_fx("Проигрыш")
	await wait(1.3)
	end_round()
	_idle()

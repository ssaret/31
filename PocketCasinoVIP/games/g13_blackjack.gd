extends "res://scripts/base_game.gd"
## 13. Блэкджек (21): крупные контрастные карты, Ещё / Хватит / Удвоить.

var deck: Array = []
var dealer: Array = []
var player: Array = []
var dealer_views: Array = []
var player_views: Array = []
var d_row: Control
var p_row: Control
var d_label: Label
var p_label: Label
var cw := 46.0
var ch := 64.0
var stake: float = 0.0
var playing := false


func _configure() -> void:
	title_text = "Блэкджек"


func build_field(f: Control) -> void:
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_top = 14
	vb.add_theme_constant_override("separation", 2)
	f.add_child(vb)
	d_label = UI.label("Дилер", 11, Color(0.8, 0.8, 0.9))
	vb.add_child(d_label)
	d_row = Control.new()
	d_row.custom_minimum_size = Vector2(0, ch)
	d_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(d_row)
	p_label = UI.label("Ты", 11, Color(0.8, 0.8, 0.9))
	vb.add_child(p_label)
	p_row = Control.new()
	p_row.custom_minimum_size = Vector2(0, ch)
	p_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(p_row)
	_idle()


func _idle() -> void:
	clear_actions()
	add_action("РАЗДАТЬ", _deal, Color(0.1, 0.5, 0.2))


func _draw_card(hand: Array, views: Array, row: Control, up: bool) -> Control:
	var c: Vector2i = deck.pop_back()
	hand.append(c)
	var v := make_card(c.x, c.y, up, cw, ch)
	row.add_child(v)
	views.append(v)
	layout_cards(row, views, cw, ch, true)
	Sfx.sfx("card")
	return v


func _clear_table() -> void:
	for v in dealer_views + player_views:
		v.queue_free()
	dealer_views.clear()
	player_views.clear()
	dealer.clear()
	player.clear()


func _deal() -> void:
	if busy or not take_bet():
		return
	stake = bet
	_clear_table()
	deck = Cards.new_deck()
	playing = true
	_draw_card(player, player_views, p_row, true)
	await wait(0.25)
	_draw_card(dealer, dealer_views, d_row, true)
	await wait(0.25)
	_draw_card(player, player_views, p_row, true)
	await wait(0.25)
	_draw_card(dealer, dealer_views, d_row, false)
	_upd_labels(false)
	if Cards.bj_total(player) == 21:
		await _dealer_play()
		return
	clear_actions()
	add_action("Ещё", _hit)
	add_action("Хватит", _stand)
	var dbl := add_action("Удвоить", _double, Color(0.5, 0.35, 0.05))
	dbl.disabled = GameState.balance < stake


func _upd_labels(reveal: bool) -> void:
	p_label.text = "Ты: %d" % Cards.bj_total(player)
	if reveal:
		d_label.text = "Дилер: %d" % Cards.bj_total(dealer)
	else:
		d_label.text = "Дилер: %d + ?" % Cards.bj_value(dealer[0].x) if dealer.size() > 0 else "Дилер"


func _hit() -> void:
	_draw_card(player, player_views, p_row, true)
	_upd_labels(false)
	if Cards.bj_total(player) > 21:
		clear_actions()
		await _finish("bust")
	elif Cards.bj_total(player) == 21:
		await _stand()


func _stand() -> void:
	clear_actions()
	await _dealer_play()


func _double() -> void:
	if not spend(stake):
		return
	stake *= 2
	clear_actions()
	_draw_card(player, player_views, p_row, true)
	_upd_labels(false)
	await wait(0.4)
	if Cards.bj_total(player) > 21:
		await _finish("bust")
	else:
		await _dealer_play()


func _dealer_play() -> void:
	dealer_views[1].flip_to(true)
	await wait(0.4)
	_upd_labels(true)
	if Cards.bj_total(player) <= 21:
		while Cards.bj_total(dealer) < 17:
			await wait(0.45)
			_draw_card(dealer, dealer_views, d_row, true)
			_upd_labels(true)
	await wait(0.4)
	var pt := Cards.bj_total(player)
	var dt := Cards.bj_total(dealer)
	if pt == 21 and player.size() == 2 and not (dt == 21 and dealer.size() == 2):
		await _finish("blackjack")
	elif pt > 21:
		await _finish("bust")
	elif dt > 21 or pt > dt:
		await _finish("win")
	elif pt == dt:
		await _finish("push")
	else:
		await _finish("lose")


func _finish(res: String) -> void:
	playing = false
	match res:
		"blackjack":
			pay(GameState.money_round(stake * 2.5), "БЛЭКДЖЕК!")
		"win":
			pay(stake * 2, "победа")
		"push":
			GameState.add_balance(stake)
			toast("Ничья, ставка возвращена")
		"bust":
			lose_fx("Перебор!")
		_:
			lose_fx("Дилер выиграл")
	await wait(1.4)
	end_round()
	_idle()

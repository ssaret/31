extends "res://scripts/base_game.gd"
## 17. Европейская рулетка: вращающееся колесо, физика шарика, ставки на цвета/дюжины/числа.

const ORDER := [0, 32, 15, 19, 4, 21, 2, 25, 17, 34, 6, 27, 13, 36, 11, 30, 8, 23, 10, 5, 24, 16, 33, 1, 20, 14, 31, 9, 22, 18, 29, 7, 28, 12, 35, 3, 26]
const REDS := [1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36]

class RWheel extends Control:
	var wheel_angle := 0.0
	var ball_angle := 0.0
	var ball_k := 1.0
	var ball_on := false
	var result := -1
	var order: Array = []
	var reds: Array = []

	func _draw() -> void:
		var R := minf(size.x, size.y) * 0.5 - 4.0
		var c := size * 0.5
		var n := order.size()
		var sa := TAU / float(n)
		draw_circle(c, R, Color(0.35, 0.2, 0.08))
		for i in n:
			var a0 := wheel_angle + float(i) * sa - PI / 2.0 - sa * 0.5
			var pts := PackedVector2Array()
			for k in 5:
				var a := a0 + sa * float(k) / 4.0
				pts.append(c + Vector2(cos(a), sin(a)) * R * 0.92)
			for k in 5:
				var a := a0 + sa * float(4 - k) / 4.0
				pts.append(c + Vector2(cos(a), sin(a)) * R * 0.62)
			var num: int = order[i]
			var col := Color(0.05, 0.05, 0.06)
			if num == 0:
				col = Color(0.1, 0.55, 0.2)
			elif reds.has(num):
				col = Color(0.75, 0.08, 0.1)
			draw_colored_polygon(pts, col)
		draw_arc(c, R * 0.92, 0, TAU, 64, Color(1, 0.85, 0.3), 2.0, true)
		draw_arc(c, R * 0.62, 0, TAU, 48, Color(1, 0.85, 0.3), 2.0, true)
		draw_circle(c, R * 0.58, Color(0.08, 0.05, 0.03))
		draw_arc(c, R * 0.3, 0, TAU, 24, Color(1, 0.85, 0.3, 0.7), 1.5, true)
		if result >= 0:
			var col2 := Color(1, 1, 1)
			if result == 0:
				col2 = Color(0.3, 1, 0.4)
			elif reds.has(result):
				col2 = Color(1, 0.35, 0.35)
			preload("res://scripts/sym_draw.gd").text_c(self, str(result), c, int(R * 0.6), col2, Color(0, 0, 0), 4)
		if ball_on:
			var br := R * (0.62 + 0.30 * ball_k)
			draw_circle(c + Vector2(cos(ball_angle), sin(ball_angle)) * br, 4.5, Color(1, 1, 1))
			draw_circle(c + Vector2(cos(ball_angle), sin(ball_angle)) * br - Vector2(1, 1), 1.5, Color(1, 1, 1, 0.9))

var wv: Control
var bets := {}
var spot_btns := {}
var num := 17
var num_label: Label
var spinning := false
var total_label: Label
var _fin := 0.0
var _w0 := 0.0
var _w_speed := 1.2
var _target := 0
var _ball_final := 0.0
var _turns := 7.0
var _bstart := 0.0


func _configure() -> void:
	title_text = "Рулетка"


func build_field(f: Control) -> void:
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_top = 14
	vb.add_theme_constant_override("separation", 2)
	f.add_child(vb)
	wv = RWheel.new()
	wv.order = ORDER
	wv.reds = REDS
	wv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wv.custom_minimum_size = Vector2(0, 80)
	vb.add_child(wv)
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 2)
	vb.add_child(r1)
	for k in [["R", "Красное", Color(0.6, 0.08, 0.1)], ["B", "Чёрное", Color(0.1, 0.1, 0.14)], ["D1", "1-12", Color(0.2, 0.3, 0.5)], ["D2", "13-24", Color(0.2, 0.3, 0.5)], ["D3", "25-36", Color(0.2, 0.3, 0.5)]]:
		var b := UI.button(k[1], k[2], 10)
		b.custom_minimum_size = Vector2(0, 26)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var key: String = k[0]
		b.pressed.connect(func(): _add_bet(key))
		r1.add_child(b)
		spot_btns[key] = b
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 3)
	r2.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(r2)
	var bm := UI.button("-", Color(0.3, 0.3, 0.4), 11)
	bm.custom_minimum_size = Vector2(28, 24)
	bm.pressed.connect(func(): _step_num(-1))
	r2.add_child(bm)
	num_label = UI.label("17", 13, Color(1, 0.9, 0.4))
	num_label.custom_minimum_size = Vector2(28, 0)
	r2.add_child(num_label)
	var bp := UI.button("+", Color(0.3, 0.3, 0.4), 11)
	bp.custom_minimum_size = Vector2(28, 24)
	bp.pressed.connect(func(): _step_num(1))
	r2.add_child(bp)
	var bn := UI.button("Число x36", Color(0.5, 0.35, 0.05), 10)
	bn.custom_minimum_size = Vector2(0, 24)
	bn.pressed.connect(func(): _add_bet("N%d" % num))
	r2.add_child(bn)
	total_label = UI.label("", 10)
	r2.add_child(total_label)
	add_action("Сброс", _clear_bets, Color(0.3, 0.3, 0.4))
	add_action("КРУТИТЬ", _spin, Color(0.1, 0.5, 0.2))


func _step_num(d: int) -> void:
	num = posmod(num + d, 37)
	num_label.text = str(num)
	Sfx.sfx("tick")


func _add_bet(key: String) -> void:
	if spinning:
		return
	if not spend(bet):
		return
	bets[key] = float(bets.get(key, 0.0)) + bet
	_upd()


func _upd() -> void:
	var tot: float = 0.0
	for k in bets:
		tot += float(bets[k])
	total_label.text = "стол: %s" % GameState.fmt(tot)
	for key in spot_btns:
		var b: Button = spot_btns[key]
		var base: String = {"R": "Красное", "B": "Чёрное", "D1": "1-12", "D2": "13-24", "D3": "25-36"}[key]
		b.text = base if not bets.has(key) else "%s\n%s" % [base, GameState.fmt(float(bets[key]))]


func _clear_bets() -> void:
	if spinning:
		return
	var tot: float = 0.0
	for k in bets:
		tot += float(bets[k])
	if tot > 0:
		GameState.add_balance(tot)
	bets.clear()
	_upd()


func _spin() -> void:
	if spinning or bets.is_empty():
		if bets.is_empty():
			toast("Сначала сделай ставку")
		return
	spinning = true
	busy = true
	_refresh_bet_ui()
	wv.result = -1
	wv.ball_on = true
	_target = randi() % 37
	var idx: int = ORDER.find(_target)
	var sa := TAU / 37.0
	_w0 = wv.wheel_angle
	var wT: float = _w0 + _w_speed * 5.2
	_ball_final = wT + float(idx) * sa - PI / 2.0
	_bstart = _ball_final + _turns * TAU
	Sfx.sfx("whoosh")
	var tw := create_tween()
	tw.tween_method(_step, 0.0, 1.0, 5.2)
	await tw.finished
	_finish()


func _step(t: float) -> void:
	wv.wheel_angle = _w0 + _w_speed * 5.2 * t
	var e := 1.0 - pow(1.0 - t, 3.0)
	wv.ball_angle = _ball_final + (_bstart - _ball_final) * (1.0 - e)
	var k := 1.0
	if t > 0.62:
		var u := clampf((t - 0.62) / 0.3, 0.0, 1.0)
		k = 1.0 - smoothstep(0.0, 1.0, u)
		if t < 0.95:
			k += sin((t - 0.62) * 45.0) * 0.06 * (1.0 - u)
			if int((t - 0.62) * 45.0 / PI) != int((t - 0.62 - 0.01) * 45.0 / PI):
				Sfx.sfx("ball")
	wv.ball_k = clampf(k, 0.0, 1.0)


func _finish() -> void:
	wv.result = _target
	var win: float = 0.0
	var is_red := REDS.has(_target)
	for key in bets:
		var amt: float = float(bets[key])
		var hit := false
		var mult := 2
		match key:
			"R":
				hit = is_red
			"B":
				hit = _target != 0 and not is_red
			"D1":
				hit = _target >= 1 and _target <= 12
				mult = 3
			"D2":
				hit = _target >= 13 and _target <= 24
				mult = 3
			"D3":
				hit = _target >= 25
				mult = 3
			_:
				hit = key == "N%d" % _target
				mult = 36
		if hit:
			win += amt * mult
	bets.clear()
	_upd()
	if win > 0:
		pay(win, "число %d" % _target)
	else:
		lose_fx("Выпало %d" % _target)
	await wait(1.6)
	wv.ball_on = false
	spinning = false
	end_round()

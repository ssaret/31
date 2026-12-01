extends "res://scripts/base_game.gd"
## 16. Больше-Меньше: угадай следующую карту, множитель серии растёт, «Забрать» в любой момент.

var cur_rank := 7
var cur_view: Control
var holder: Control
var pot: float = 0.0
var streak := 0
var playing := false
var cw := 58.0
var ch := 82.0
var info: Label
var hi_btn: Button
var lo_btn: Button
var cash_btn: Button


func _configure() -> void:
	title_text = "Больше-Меньше"


func build_field(f: Control) -> void:
	holder = Control.new()
	holder.set_anchors_preset(Control.PRESET_CENTER)
	holder.offset_left = -cw * 0.5
	holder.offset_right = cw * 0.5
	holder.offset_top = -ch * 0.5 + 6
	holder.offset_bottom = ch * 0.5 + 6
	f.add_child(holder)
	info = UI.label("", 12, Color(1, 0.9, 0.5))
	info.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	info.grow_horizontal = Control.GROW_DIRECTION_BOTH
	info.grow_vertical = Control.GROW_DIRECTION_BEGIN
	f.add_child(info)
	_show_card(randi_range(2, 12), randi() % 4, false)
	_idle()


func _show_card(r: int, s: int, anim: bool) -> void:
	if cur_view:
		cur_view.queue_free()
	cur_rank = r
	cur_view = make_card(r, s, true, cw, ch)
	cur_view.position = Vector2.ZERO
	holder.add_child(cur_view)
	if anim:
		cur_view.pivot_offset = Vector2(cw * 0.5, ch * 0.5)
		cur_view.scale = Vector2(0.2, 1.0)
		var tw := cur_view.create_tween()
		tw.tween_property(cur_view, "scale", Vector2.ONE, 0.2)
		Sfx.sfx("card")


func _idle() -> void:
	clear_actions()
	add_action("СТАРТ", _start, Color(0.1, 0.5, 0.2))
	info.text = "Угадай: следующая карта выше или ниже"


func _p_hi() -> float:
	return float(13 - cur_rank) / 13.0


func _p_lo() -> float:
	return float(cur_rank - 1) / 13.0


func _start() -> void:
	if busy or not take_bet():
		return
	pot = bet
	streak = 0
	playing = true
	_show_card(randi_range(2, 12), randi() % 4, true)
	_buttons()


func _buttons() -> void:
	clear_actions()
	var ph := _p_hi()
	var pl := _p_lo()
	hi_btn = add_action("Выше x%.2f" % (0.97 / ph) if ph > 0.0 else "Выше -", func(): _guess(true))
	hi_btn.disabled = ph <= 0.0
	lo_btn = add_action("Ниже x%.2f" % (0.97 / pl) if pl > 0.0 else "Ниже -", func(): _guess(false))
	lo_btn.disabled = pl <= 0.0
	if streak > 0:
		cash_btn = add_action("Забрать", _cash, Color(0.1, 0.5, 0.2))
	info.text = "Банк: %s  серия: %d" % [GameState.fmt(pot), streak]


func _guess(higher: bool) -> void:
	if not playing:
		return
	var p := _p_hi() if higher else _p_lo()
	var prev := cur_rank
	var nr := randi_range(1, 13)
	clear_actions()
	_show_card(nr, randi() % 4, true)
	await wait(0.6)
	var ok := (nr > prev) if higher else (nr < prev)
	if ok:
		pot = GameState.money_round(pot * 0.97 / p)
		streak += 1
		Sfx.sfx("win")
		Fx.burst(field_center(), Color(1, 0.85, 0.3), 16, 160.0)
		_buttons()
	else:
		playing = false
		lose_fx("Не угадал")
		await wait(1.0)
		end_round()
		_idle()


func _cash() -> void:
	if not playing:
		return
	playing = false
	pay(pot, "серия %d" % streak)
	await wait(0.8)
	end_round()
	_idle()

extends "res://scripts/base_game.gd"
## 12. Напёрстки: 3 стаканчика, плавное перетасовывание с возрастающей скоростью.

class Cup extends Control:
	signal tapped(cup)
	var lift := 0.0:
		set(v):
			lift = v
			queue_redraw()
	var has_ball := false
	var ball_visible := false

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			tapped.emit(self)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if ball_visible and has_ball:
			draw_circle(Vector2(w * 0.5, h - 8), 9, Color(1, 0.2, 0.2))
			draw_circle(Vector2(w * 0.5 - 3, h - 11), 3, Color(1, 1, 1, 0.7))
		var y := -lift
		var pts := PackedVector2Array([Vector2(w * 0.25, y + 4), Vector2(w * 0.75, y + 4), Vector2(w * 0.95, y + h - 2), Vector2(w * 0.05, y + h - 2)])
		draw_colored_polygon(pts, Color(0.75, 0.15, 0.15))
		draw_colored_polygon(PackedVector2Array([Vector2(w * 0.3, y + 8), Vector2(w * 0.42, y + 8), Vector2(w * 0.3, y + h - 8), Vector2(w * 0.16, y + h - 8)]), Color(1, 1, 1, 0.25))
		draw_rect(Rect2(w * 0.04, y + h - 10, w * 0.92, 8), Color(1, 0.8, 0.2))
		draw_rect(Rect2(w * 0.22, y, w * 0.56, 6), Color(0.9, 0.25, 0.25))

var table: Control
var cups: Array = []
var slots: Array = []
var streak := 0
var accepting := false
var cw := 58.0
var ch := 72.0


func _configure() -> void:
	title_text = "Напёрстки"


func build_field(f: Control) -> void:
	table = Control.new()
	table.set_anchors_preset(Control.PRESET_FULL_RECT)
	table.offset_top = 22
	f.add_child(table)
	for i in 3:
		var c := Cup.new()
		c.size = Vector2(cw, ch)
		c.tapped.connect(_picked)
		table.add_child(c)
		cups.append(c)
		slots.append(c)
	add_action("ИГРАТЬ", _play, Color(0.1, 0.5, 0.2))


func _slot_pos(i: int) -> Vector2:
	var w := maxf(table.size.x, 200.0)
	return Vector2(w * (0.2 + 0.3 * float(i)) - cw * 0.5, maxf(0.0, (table.size.y - ch) * 0.5))


func field_ready() -> void:
	for i in 3:
		slots[i].position = _slot_pos(i)


func _play() -> void:
	if busy or not take_bet():
		return
	for i in 3:
		slots[i].position = _slot_pos(i)
		slots[i].has_ball = false
	var ball_slot := randi() % 3
	slots[ball_slot].has_ball = true
	for c in cups:
		c.ball_visible = true
	var tw := create_tween()
	tw.tween_property(slots[ball_slot], "lift", 30.0, 0.35)
	await tw.finished
	slots[ball_slot].queue_redraw()
	await wait(0.7)
	tw = create_tween()
	tw.tween_property(slots[ball_slot], "lift", 0.0, 0.3)
	await tw.finished
	for c in cups:
		c.ball_visible = false
		c.queue_redraw()
	var n := 6 + streak * 2
	var dur := maxf(0.11, 0.34 - 0.04 * float(streak))
	for k in n:
		await _swap(dur)
	toast("Где шарик?", Color(1, 0.9, 0.4))
	accepting = true


func _swap(dur: float) -> void:
	var i := randi() % 3
	var j := (i + 1 + randi() % 2) % 3
	var a: Control = slots[i]
	var b: Control = slots[j]
	var pa := _slot_pos(i)
	var pb := _slot_pos(j)
	slots[i] = b
	slots[j] = a
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_method(func(t: float): a.position = pa.lerp(pb, t) + Vector2(0, sin(t * PI) * 16.0), 0.0, 1.0, dur)
	tw.tween_method(func(t: float): b.position = pb.lerp(pa, t) - Vector2(0, sin(t * PI) * 16.0), 0.0, 1.0, dur)
	Sfx.sfx("tick")
	await tw.finished


func _picked(cup) -> void:
	if not accepting:
		return
	accepting = false
	for c in cups:
		c.ball_visible = true
	var tw := create_tween()
	tw.tween_property(cup, "lift", 30.0, 0.25)
	await tw.finished
	if cup.has_ball:
		streak += 1
		pay(GameState.money_round(bet * 2.88), "x2.88")
	else:
		streak = 0
		for c in cups:
			if c.has_ball:
				c.lift = 30.0
				c.queue_redraw()
		lose_fx("Не угадал")
	await wait(1.1)
	for c in cups:
		c.lift = 0.0
		c.ball_visible = false
		c.queue_redraw()
	end_round()

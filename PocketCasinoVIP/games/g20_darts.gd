extends "res://scripts/base_game.gd"
## 20. Lucky Darts: мишень движется, тапни, когда центр под прицелом.

class DartBoard extends Control:
	signal landed(rel, dist_ratio)
	var t := 0.0
	var sx := 1.3
	var sy := 1.9
	var p1 := 0.0
	var p2 := 0.0
	var R := 50.0
	var flying := false
	var ft := 0.0
	var stuck: Array = []
	var speed := 1.0

	func _ready() -> void:
		p1 = randf() * TAU
		p2 = randf() * TAU
		sx = randf_range(1.1, 1.6)
		sy = randf_range(1.6, 2.2)

	func _aim() -> Vector2:
		return size * 0.5

	func _bc() -> Vector2:
		var ax := minf(size.x * 0.5 - R - 2.0, R * 1.4)
		var ay := minf(size.y * 0.5 - R - 2.0, R * 0.9)
		return _aim() + Vector2(sin(t * sx + p1) * ax, sin(t * sy + p2) * maxf(ay, 4.0))

	func throw_dart() -> void:
		if flying:
			return
		flying = true
		ft = 0.0

	func _process(d: float) -> void:
		R = minf(size.x, size.y) * 0.36
		t += d * speed
		if flying:
			ft += d
			if ft >= 0.18:
				flying = false
				var rel := _aim() - _bc()
				stuck.append(rel)
				landed.emit(rel, rel.length() / R)
		queue_redraw()

	func clear_darts() -> void:
		stuck.clear()

	func _draw() -> void:
		var c := _bc()
		var rings := [1.0, 0.7, 0.4, 0.15]
		var cols := [Color(0.15, 0.15, 0.18), Color(0.7, 0.12, 0.12), Color(0.95, 0.95, 0.9), Color(0.2, 0.7, 0.3)]
		for i in 4:
			draw_circle(c, R * float(rings[i]), cols[i])
		draw_arc(c, R, 0, TAU, 40, Color(1, 0.85, 0.3), 2.0, true)
		draw_circle(c, R * 0.15 * 0.4, Color(1, 0.9, 0.2))
		for s in stuck:
			var p: Vector2 = c + s
			draw_line(p, p + Vector2(10, -14), Color(0.9, 0.9, 1), 2.0)
			draw_circle(p, 2.5, Color(1, 0.3, 0.3))
		var a := _aim()
		var xc := Color(1, 1, 1, 0.8)
		draw_line(a + Vector2(-10, 0), a + Vector2(10, 0), xc, 1.5)
		draw_line(a + Vector2(0, -10), a + Vector2(0, 10), xc, 1.5)
		draw_arc(a, 7.0, 0, TAU, 16, xc, 1.5)
		if flying:
			var k := ft / 0.18
			var from := Vector2(size.x * 0.5, size.y + 10.0)
			var p2 := from.lerp(a, k)
			draw_line(p2, p2 + Vector2(6, 16), Color(0.9, 0.9, 1), 2.5)
			draw_circle(p2, 3.0, Color(1, 0.3, 0.3))

var board: Control
var throw_btn: Button
var round_active := false
var stake_now: float = 0.0


func _configure() -> void:
	title_text = "Lucky Darts"


func build_field(f: Control) -> void:
	board = DartBoard.new()
	board.set_anchors_preset(Control.PRESET_FULL_RECT)
	board.offset_top = 14
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.add_child(board)
	board.landed.connect(_on_landed)
	throw_btn = add_action("БРОСОК", _throw, Color(0.1, 0.5, 0.2))
	var hint := UI.label("Центр x15 | ближний круг x5 | x2 | x0.8", 10, Color(1, 0.95, 0.7))
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	f.add_child(hint)


func _throw() -> void:
	if round_active:
		return
	if not take_bet():
		return
	round_active = true
	throw_btn.disabled = true
	board.clear_darts()
	Sfx.sfx("whoosh")
	board.throw_dart()


func _on_landed(_rel: Vector2, ratio: float) -> void:
	var m := 0.0
	if ratio <= 0.15:
		m = 15.0
	elif ratio <= 0.4:
		m = 5.0
	elif ratio <= 0.7:
		m = 2.0
	elif ratio <= 1.0:
		m = 0.8
	Sfx.sfx("stop")
	Fx.vibrate(40)
	if m > 0.0:
		pay(GameState.money_round(bet * m), "x%s" % str(m))
	else:
		lose_fx("Мимо мишени")
	await wait(1.4)
	round_active = false
	throw_btn.disabled = false
	end_round()

extends "res://scripts/base_game.gd"
## 10. Crash (Ракета): ракета летит по графику, дым и искры; забери выигрыш до взрыва.

class CrashView extends Control:
	signal crashed(at_mult, rocket_pos)
	signal updated(mult)
	var running := false
	var done := true
	var t := 0.0
	var mult := 1.0
	var crash_at := 2.0
	var time_scale := 1.0
	var pts: Array = []
	var smoke: Array = []
	var sparks: Array = []
	var _acc := 0.0
	var _smoke_acc := 0.0
	var boom := 0.0

	func launch(c: float) -> void:
		crash_at = c
		t = 0.0
		mult = 1.0
		running = true
		done = false
		time_scale = 1.0
		pts = [Vector2(0, 1)]
		smoke.clear()
		sparks.clear()
		boom = 0.0

	func _process(d: float) -> void:
		boom = maxf(0.0, boom - d)
		if running:
			var dt := d * time_scale
			t += dt
			mult = exp(0.2 * t)
			_acc += dt
			if _acc > 0.06:
				_acc = 0.0
				pts.append(Vector2(t, mult))
			if mult >= crash_at:
				mult = crash_at
				running = false
				done = true
				boom = 1.2
				var rp := _rocket_pos()
				crashed.emit(crash_at, global_position + rp)
			else:
				updated.emit(mult)
				_smoke_acc += d
				if _smoke_acc > 0.03:
					_smoke_acc = 0.0
					var rp2 := _rocket_pos()
					smoke.append([rp2, 0.0, Vector2(randf_range(-8, 8), randf_range(6, 22))])
					if randf() < 0.5:
						sparks.append([rp2, 0.0, Vector2(randf_range(-40, 40), randf_range(10, 60))])
		for s in smoke:
			s[1] += d
			s[0] += s[2] * d
		for s in sparks:
			s[1] += d
			s[0] += s[2] * d
		smoke = smoke.filter(func(s): return s[1] < 0.9)
		sparks = sparks.filter(func(s): return s[1] < 0.4)
		queue_redraw()

	func _map(p: Vector2) -> Vector2:
		var pad := 14.0
		var tmax := maxf(6.0, t * 1.15)
		var mmax := maxf(2.0, mult * 1.18)
		var w := size.x - pad * 2.0
		var h := size.y - pad * 2.0
		return Vector2(pad + p.x / tmax * w, size.y - pad - (p.y - 1.0) / (mmax - 1.0) * h)

	func _rocket_pos() -> Vector2:
		return _map(Vector2(t, mult))

	func _draw() -> void:
		var acc: Color = GameState.pal()["accent"]
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.35))
		draw_rect(Rect2(Vector2.ZERO, size), acc, false, 1.5)
		if pts.size() > 1:
			var line := PackedVector2Array()
			for p in pts:
				line.append(_map(p))
			line.append(_rocket_pos())
			draw_polyline(line, Color(0.3, 1, 0.6) if not done or boom > 0.0 else Color(1, 0.4, 0.3), 3.0, true)
		for s in smoke:
			var k: float = s[1] / 0.9
			draw_circle(s[0], 3.0 + 7.0 * k, Color(0.8, 0.8, 0.85, 0.4 * (1.0 - k)))
		for s in sparks:
			var k2: float = s[1] / 0.4
			draw_circle(s[0], 1.6, Color(1, 0.8, 0.2, 1.0 - k2))
		if running:
			var rp := _rocket_pos()
			var ang := -0.9
			if pts.size() > 2:
				var a2 := _map(pts[pts.size() - 2])
				ang = (rp - a2).angle()
			draw_set_transform(rp, ang, Vector2.ONE)
			var fl := 5.0 + randf() * 5.0
			draw_colored_polygon(PackedVector2Array([Vector2(-8, -3), Vector2(-8 - fl, 0), Vector2(-8, 3)]), Color(1, 0.6, 0.1))
			preload("res://scripts/sym_draw.gd").ell(self, Vector2(0, 0), 10, 4.5, Color(0.9, 0.92, 1))
			draw_colored_polygon(PackedVector2Array([Vector2(8, -4), Vector2(15, 0), Vector2(8, 4)]), Color(1, 0.2, 0.2))
			draw_colored_polygon(PackedVector2Array([Vector2(-6, -4), Vector2(-10, -9), Vector2(-2, -4)]), Color(1, 0.2, 0.2))
			draw_colored_polygon(PackedVector2Array([Vector2(-6, 4), Vector2(-10, 9), Vector2(-2, 4)]), Color(1, 0.2, 0.2))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var txt := "x%.2f" % mult
		var col := Color(0.4, 1, 0.6)
		if done and boom <= 0.0 and pts.size() > 1:
			txt = "x%.2f  BOOM" % mult
			col = Color(1, 0.4, 0.3)
		preload("res://scripts/sym_draw.gd").text_c(self, txt, Vector2(size.x * 0.5, size.y * 0.2), 26, col, Color(0, 0, 0), 5)

var view: Control
var cash_btn: Button
var flying := false
var cashed := false


func _configure() -> void:
	title_text = "Crash Ракета"


func build_field(f: Control) -> void:
	view = CrashView.new()
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	view.offset_top = 18
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.add_child(view)
	view.crashed.connect(_on_crash)
	view.updated.connect(_on_update)
	add_action("СТАРТ", _start, Color(0.1, 0.5, 0.2))


func _gen_crash() -> float:
	var r := randf()
	if r < 0.03:
		return 1.0
	return clampf(0.97 / (1.0 - r), 1.0, 200.0)


func _start() -> void:
	if busy or not take_bet():
		return
	clear_actions()
	cash_btn = add_action("ЗАБРАТЬ", _cash, Color(0.1, 0.5, 0.2))
	cashed = false
	flying = true
	Sfx.sfx("rocket")
	view.launch(_gen_crash())
	if view.crash_at <= 1.0:
		view.mult = 1.0


func _on_update(m: float) -> void:
	if cash_btn and is_instance_valid(cash_btn) and not cashed:
		cash_btn.text = "ЗАБРАТЬ %s" % GameState.fmt(GameState.money_round(bet * m))


func _cash() -> void:
	if not flying or cashed or not view.running:
		return
	cashed = true
	var m: float = view.mult
	view.time_scale = 6.0
	cash_btn.disabled = true
	pay(GameState.money_round(bet * m), "x%.2f" % m)


func _on_crash(at: float, pos: Vector2) -> void:
	flying = false
	Sfx.sfx("explode")
	Fx.shake(cam, 10.0, 0.6)
	Fx.vibrate(250)
	Fx.burst(pos, Color(1, 0.5, 0.1), 60, 300.0, 1.0)
	Fx.burst(pos, Color(1, 0.9, 0.5), 30, 200.0, 0.7)
	if not cashed:
		lose_fx("Взрыв на x%.2f" % at)
	await wait(1.2)
	end_round()
	clear_actions()
	add_action("СТАРТ", _start, Color(0.1, 0.5, 0.2))

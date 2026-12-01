extends "res://scripts/base_game.gd"
## 11. Колесо Фортуны: раскрути свайпом; физическая стрелка-трещотка и вибрация на каждом секторе.

const MULTS := [0.0, 0.5, 0.0, 1.0, 0.0, 2.0, 0.0, 0.5, 0.0, 2.0, 0.5, 5.0]

class WheelView extends Control:
	signal released(vel)
	signal stopped(idx)
	signal clicked
	var rot := 0.0
	var omega := 0.0
	var spinning := false
	var dragging := false
	var last_ang := 0.0
	var last_t := 0.0
	var vel := 0.0
	var kick := 0.0
	var last_idx := 0
	var mults: Array = []

	func _center() -> Vector2:
		return size * 0.5

	func _sector_idx() -> int:
		var sa := TAU / float(mults.size())
		return floori(posmod_f(-rot, TAU) / sa) % mults.size()

	func posmod_f(a: float, b: float) -> float:
		return fposmod(a, b)

	func _gui_input(ev: InputEvent) -> void:
		if spinning:
			return
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				dragging = true
				last_ang = (ev.position - _center()).angle()
				last_t = Time.get_ticks_msec() / 1000.0
				vel = 0.0
			else:
				if dragging:
					dragging = false
					if absf(vel) > 3.0:
						released.emit(vel)
		elif ev is InputEventMouseMotion and dragging:
			var a: float = (ev.position - _center()).angle()
			var da := wrapf(a - last_ang, -PI, PI)
			var now := Time.get_ticks_msec() / 1000.0
			var dt := maxf(0.005, now - last_t)
			vel = lerpf(vel, da / dt, 0.5)
			rot += da
			last_ang = a
			last_t = now
			_check_click()
			queue_redraw()

	func spin(w: float) -> void:
		omega = signf(w) * clampf(absf(w), 9.0, 22.0)
		spinning = true

	func _check_click() -> void:
		var idx := _sector_idx()
		if idx != last_idx:
			last_idx = idx
			kick = 0.6
			clicked.emit()

	func _process(d: float) -> void:
		if spinning:
			rot += omega * d
			omega *= pow(0.55, d)
			omega -= signf(omega) * 0.5 * d
			_check_click()
			if absf(omega) < 0.15:
				spinning = false
				omega = 0.0
				stopped.emit(_sector_idx())
		kick = maxf(0.0, kick - d * 4.0)
		queue_redraw()

	func _draw() -> void:
		var R := minf(size.x, size.y) * 0.5 - 10.0
		var c := _center() + Vector2(0, 6)
		var n := mults.size()
		var sa := TAU / float(n)
		draw_circle(c, R + 6.0, Color(0.9, 0.7, 0.2))
		for i in n:
			var a0 := -PI / 2.0 + rot + float(i) * sa
			var pts := PackedVector2Array([c])
			for k in 9:
				var a := a0 + sa * float(k) / 8.0
				pts.append(c + Vector2(cos(a), sin(a)) * R)
			var m: float = mults[i]
			var col := Color(0.18, 0.18, 0.22)
			if m >= 5.0:
				col = Color(0.95, 0.75, 0.1)
			elif m >= 2.0:
				col = Color(0.2, 0.6, 0.95)
			elif m >= 1.0:
				col = Color(0.2, 0.75, 0.4)
			elif m > 0.0:
				col = Color(0.85, 0.4, 0.15)
			if i % 2 == 1:
				col = col.darkened(0.2)
			draw_colored_polygon(pts, col)
			draw_set_transform(c, a0 + sa * 0.5, Vector2.ONE)
			var txt := "x%s" % str(m) if m > 0.0 else "0"
			draw_string(ThemeDB.fallback_font, Vector2(R * 0.5, 5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_circle(c, R * 0.16, Color(0.95, 0.8, 0.3))
		draw_arc(c, R, 0, TAU, 48, Color(1, 1, 1, 0.6), 2.0, true)
		# стрелка-трещотка
		var pa := PI / 2.0 + kick * 0.8
		draw_set_transform(Vector2(c.x, c.y - R - 2), pa - PI / 2.0, Vector2.ONE)
		draw_colored_polygon(PackedVector2Array([Vector2(-8, -10), Vector2(8, -10), Vector2(0, 14)]), Color(0.95, 0.15, 0.15))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

var wheel: Control
var last_vib := 0.0


func _configure() -> void:
	title_text = "Колесо Фортуны"


func build_field(f: Control) -> void:
	wheel = WheelView.new()
	wheel.mults = MULTS
	wheel.set_anchors_preset(Control.PRESET_FULL_RECT)
	wheel.offset_top = 14
	f.add_child(wheel)
	wheel.released.connect(_on_release)
	wheel.stopped.connect(_on_stop)
	wheel.clicked.connect(_on_click)
	var hint := UI.label("Свайпни колесо, чтобы крутить", 11, Color(1, 0.95, 0.7))
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	f.add_child(hint)
	add_action("КРУТИТЬ", func(): _on_release(14.0), Color(0.1, 0.5, 0.2))


func _on_click() -> void:
	Sfx.sfx("tick")
	var now := Time.get_ticks_msec() / 1000.0
	if now - last_vib > 0.05:
		last_vib = now
		Fx.vibrate(12)


func _on_release(v: float) -> void:
	if busy or wheel.spinning:
		return
	if not take_bet():
		return
	wheel.spin(v)


func _on_stop(idx: int) -> void:
	var m: float = MULTS[idx]
	var amount := GameState.money_round(bet * m)
	if m > 0.0:
		pay(amount, "x%s" % str(m))
	else:
		lose_fx("Ноль")
	await wait(0.8)
	end_round()

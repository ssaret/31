extends Control
## Анимированные векторные портреты: Джек, Вайолет, Барон, хостес, охрана и крупье.

const SymDraw := preload("res://scripts/sym_draw.gd")

var who := "jack"
var talking := false
var t := 0.0
var blink := 0.0
var next_blink := 2.0
var flash := 0.0


func _process(d: float) -> void:
	t += d
	next_blink -= d
	if next_blink <= 0.0:
		blink = 0.16
		next_blink = randf_range(1.5, 4.0)
	blink = maxf(0.0, blink - d)
	flash = maxf(0.0, flash - d)
	queue_redraw()


func _ell(c: Vector2, rx: float, ry: float, col: Color) -> void:
	SymDraw.ell(self, c, rx, ry, col, 28)


func _rect(c: Vector2, w: float, h: float, col: Color) -> void:
	draw_rect(Rect2(c - Vector2(w, h) * 0.5, Vector2(w, h)), col)


func _draw() -> void:
	var s := minf(size.x, size.y)
	var u := s / 100.0
	var o := size * 0.5
	var bob := sin(t * 2.0) * 1.2 * u
	var skin := Color(0.9, 0.72, 0.55)
	var aura := Color(1, 0.7, 0.3, 0.18)
	if who == "violet":
		skin = Color(0.86, 0.76, 0.92)
		aura = Color(0.3, 0.9, 1.0, 0.2)
	elif who == "baron":
		skin = Color(0.95, 0.8, 0.7)
		aura = Color(1, 0.85, 0.3, 0.2)
	elif who == "hostess":
		skin = Color(0.92, 0.68, 0.58)
		aura = Color(1.0, 0.18, 0.48, 0.22)
	elif who == "guard":
		skin = Color(0.64, 0.48, 0.39)
		aura = Color(0.2, 0.8, 1.0, 0.14)
	elif who == "dealer":
		skin = Color(0.8, 0.59, 0.47)
		aura = Color(1.0, 0.76, 0.25, 0.16)
	draw_circle(o, 46.0 * u * (1.0 + 0.03 * sin(t * 3.0)), aura)
	var hc := o + Vector2(0, -6.0 * u + bob)
	# плечи / одежда
	var suit_col := Color(0.35, 0.2, 0.1)
	if who == "violet":
		suit_col = Color(0.08, 0.05, 0.14)
	elif who == "baron":
		suit_col = Color(0.05, 0.05, 0.07)
	elif who == "hostess":
		suit_col = Color(0.08, 0.025, 0.075)
	elif who == "guard":
		suit_col = Color(0.035, 0.045, 0.065)
	elif who == "dealer":
		suit_col = Color(0.12, 0.035, 0.055)
	if who == "violet":
		_ell(hc + Vector2(0, 2.0 * u), 27.0 * u, 31.0 * u, Color(0.55, 0.1, 0.85))
	elif who == "hostess":
		_ell(hc + Vector2(0, 5.0 * u), 26.0 * u, 30.0 * u, Color(0.045, 0.018, 0.065))
	_ell(o + Vector2(0, 46.0 * u + bob * 0.5), 38.0 * u, 22.0 * u, suit_col)
	if who == "hostess":
		draw_colored_polygon(PackedVector2Array([
			o + Vector2(-20.0 * u, 37.0 * u + bob),
			o + Vector2(20.0 * u, 37.0 * u + bob),
			o + Vector2(29.0 * u, 66.0 * u + bob),
			o + Vector2(-29.0 * u, 66.0 * u + bob),
		]), Color(0.11, 0.025, 0.12))
		draw_line(o + Vector2(-28.0 * u, 42.0 * u), o + Vector2(-7.0 * u, 32.0 * u + bob), skin, 3.0 * u, true)
		draw_line(o + Vector2(28.0 * u, 42.0 * u), o + Vector2(7.0 * u, 32.0 * u + bob), skin, 3.0 * u, true)
	elif who == "guard":
		_ell(o + Vector2(0, 43.0 * u), 42.0 * u, 24.0 * u, Color(0.025, 0.035, 0.055))
	elif who == "dealer":
		draw_colored_polygon(PackedVector2Array([
			o + Vector2(-10.0 * u, 30.0 * u), o + Vector2(10.0 * u, 30.0 * u),
			o + Vector2(27.0 * u, 68.0 * u), o + Vector2(-27.0 * u, 68.0 * u),
		]), Color(0.94, 0.91, 0.82))
		draw_colored_polygon(PackedVector2Array([
			o + Vector2(-8.0 * u, 31.0 * u), o + Vector2(8.0 * u, 31.0 * u),
			o + Vector2(3.0 * u, 48.0 * u), o + Vector2(-3.0 * u, 48.0 * u),
		]), Color(0.68, 0.06, 0.12))
	if who == "jack":
		_ell(o + Vector2(0, 46.0 * u + bob * 0.5), 14.0 * u, 20.0 * u, Color(0.8, 0.7, 0.45))
	elif who == "baron":
		draw_colored_polygon(PackedVector2Array([
			o + Vector2(-9.0 * u, 28.0 * u + bob), o + Vector2(9.0 * u, 28.0 * u + bob), o + Vector2(0, 52.0 * u)]), Color(0.97, 0.97, 0.97))
		_ell(hc + Vector2(0, 21.0 * u), 6.0 * u, 3.0 * u, Color(0.8, 0.1, 0.15))
	else:
		draw_line(o + Vector2(-30.0 * u, 40.0 * u), o + Vector2(-8.0 * u, 30.0 * u + bob), Color(0.2, 0.95, 1.0), 1.5 * u)
		draw_line(o + Vector2(30.0 * u, 40.0 * u), o + Vector2(8.0 * u, 30.0 * u + bob), Color(1.0, 0.2, 0.85), 1.5 * u)
	_rect(hc + Vector2(0, 20.0 * u), 12.0 * u, 10.0 * u, skin.darkened(0.15))
	# голова
	_ell(hc, 20.0 * u, 24.0 * u, skin)
	_ell(hc + Vector2(-20.0 * u, 2.0 * u), 3.0 * u, 5.0 * u, skin)
	_ell(hc + Vector2(20.0 * u, 2.0 * u), 3.0 * u, 5.0 * u, skin)
	# глаза
	var eh := 4.0 * u if blink <= 0.0 else 0.6 * u
	for sx in [-1.0, 1.0]:
		var ep: Vector2 = hc + Vector2(8.0 * u * sx, -4.0 * u)
		if who == "violet":
			continue
		if who == "guard":
			_ell(ep + Vector2(0, -1.0 * u), 5.0 * u, 3.0 * u, Color(0.015, 0.02, 0.035))
			continue
		_ell(ep, 4.5 * u, eh, Color(1, 1, 1))
		if blink <= 0.0:
			_ell(ep + Vector2(sin(t) * 0.8 * u, 0), 2.0 * u, 2.0 * u, Color(0.15, 0.1, 0.05))
	# рот
	var open := (0.5 + 0.5 * sin(t * 18.0)) * 4.0 * u if talking else 0.6 * u
	_ell(hc + Vector2(0, 13.0 * u), 5.0 * u, 1.0 * u + open * 0.5, Color(0.35, 0.05, 0.08))
	match who:
		"hostess":
			# Волосы, серьги и неоновый макияж.
			draw_colored_polygon(PackedVector2Array([
				hc + Vector2(-20.0 * u, -7.0 * u), hc + Vector2(-16.0 * u, -24.0 * u),
				hc + Vector2(-5.0 * u, -25.0 * u), hc + Vector2(-9.0 * u, -12.0 * u),
				hc + Vector2(-10.0 * u, 24.0 * u), hc + Vector2(-19.0 * u, 29.0 * u),
			]), Color(0.09, 0.018, 0.075))
			draw_colored_polygon(PackedVector2Array([
				hc + Vector2(5.0 * u, -25.0 * u), hc + Vector2(18.0 * u, -16.0 * u),
				hc + Vector2(20.0 * u, 23.0 * u), hc + Vector2(13.0 * u, 30.0 * u),
				hc + Vector2(11.0 * u, -10.0 * u), hc + Vector2(1.0 * u, -12.0 * u),
			]), Color(0.09, 0.018, 0.075))
			_ell(hc + Vector2(17.0 * u, 2.0 * u), 2.0 * u, 3.0 * u, Color(1.0, 0.78, 0.25))
			_ell(hc + Vector2(0, 12.5 * u), 6.0 * u, 1.6 * u + open * 0.35, Color(0.92, 0.08, 0.34))
			draw_line(hc + Vector2(-9.0 * u, -4.0 * u), hc + Vector2(-4.0 * u, -4.0 * u), Color(0.16, 0.05, 0.08), 1.5 * u)
		"guard":
			# Плечевые швы, гарнитура и строгая форма охраны.
			draw_line(o + Vector2(-29.0 * u, 39.0 * u), o + Vector2(-7.0 * u, 35.0 * u), Color(0.18, 0.22, 0.29), 1.5 * u)
			draw_line(o + Vector2(29.0 * u, 39.0 * u), o + Vector2(7.0 * u, 35.0 * u), Color(0.18, 0.22, 0.29), 1.5 * u)
			draw_circle(hc + Vector2(18.0 * u, 3.0 * u), 2.0 * u, Color(0.2, 0.9, 1.0))
			draw_line(hc + Vector2(18.0 * u, 3.0 * u), hc + Vector2(22.0 * u, 10.0 * u), Color(0.2, 0.9, 1.0, 0.7), 1.0 * u)
		"dealer":
			draw_colored_polygon(PackedVector2Array([
				hc + Vector2(-7.0 * u, 26.0 * u), hc + Vector2(7.0 * u, 26.0 * u),
				hc + Vector2(3.0 * u, 35.0 * u), hc + Vector2(-3.0 * u, 35.0 * u),
			]), Color(0.72, 0.08, 0.16))
			draw_line(hc + Vector2(-8.0 * u, 31.0 * u), hc + Vector2(8.0 * u, 31.0 * u), Color(1.0, 0.85, 0.38), 1.2 * u)
		"jack":
			_ell(hc + Vector2(-5.0 * u, 9.0 * u), 6.0 * u, 2.5 * u, Color(0.75, 0.75, 0.75))
			_ell(hc + Vector2(5.0 * u, 9.0 * u), 6.0 * u, 2.5 * u, Color(0.75, 0.75, 0.75))
			# шляпа
			_ell(hc + Vector2(0, -16.0 * u), 31.0 * u, 6.0 * u, Color(0.25, 0.14, 0.07))
			_ell(hc + Vector2(0, -23.0 * u), 19.0 * u, 13.0 * u, Color(0.3, 0.17, 0.08))
			_rect(hc + Vector2(0, -17.0 * u), 36.0 * u, 3.0 * u, Color(0.7, 0.1, 0.1))
			# сигара + дым
			var cig := hc + Vector2(12.0 * u, 14.0 * u)
			draw_line(cig, cig + Vector2(14.0 * u, -3.0 * u), Color(0.5, 0.3, 0.12), 2.5 * u)
			var ember := 0.6 + 0.4 * sin(t * 6.0)
			draw_circle(cig + Vector2(14.5 * u, -3.0 * u), 1.8 * u, Color(1, 0.45 + 0.3 * ember, 0.1))
			for i in 3:
				var k := fmod(t * 0.6 + float(i) * 0.33, 1.0)
				draw_circle(cig + Vector2(14.0 * u + sin(k * 6.0) * 3.0 * u, -3.0 * u - k * 30.0 * u), (2.0 + 4.0 * k) * u, Color(0.8, 0.8, 0.8, 0.35 * (1.0 - k)))
		"violet":
			# чёлка
			draw_colored_polygon(PackedVector2Array([
				hc + Vector2(-21.0 * u, -6.0 * u), hc + Vector2(-15.0 * u, -24.0 * u), hc + Vector2(15.0 * u, -24.0 * u),
				hc + Vector2(21.0 * u, -6.0 * u), hc + Vector2(8.0 * u, -14.0 * u), hc + Vector2(-8.0 * u, -12.0 * u)]), Color(0.55, 0.1, 0.85))
			for i in 4:
				var xx := (-14.0 + 9.0 * float(i)) * u
				draw_line(hc + Vector2(xx, -22.0 * u), hc + Vector2(xx + 2.0 * u, -10.0 * u), Color(0.3, 0.95, 1.0, 0.8), 1.2 * u)
			# визор
			_rect(hc + Vector2(0, -4.0 * u), 36.0 * u, 7.0 * u, Color(0.03, 0.03, 0.08))
			var glow := 0.6 + 0.4 * sin(t * 4.0)
			var scan := hc.x + sin(t * 3.0) * 15.0 * u
			draw_line(Vector2(hc.x - 16.0 * u, hc.y - 4.0 * u), Vector2(hc.x + 16.0 * u, hc.y - 4.0 * u), Color(0.2, 0.95, 1.0, 0.7 * glow), 1.5 * u)
			draw_circle(Vector2(scan, hc.y - 4.0 * u), 2.2 * u, Color(1, 1, 1, 0.9))
			# губы
			_ell(hc + Vector2(0, 12.5 * u), 5.5 * u, 1.6 * u + open * 0.35, Color(1.0, 0.2, 0.6))
			# схема на щеке
			var cc := Color(0.2, 0.95, 1.0, 0.8)
			draw_polyline(PackedVector2Array([hc + Vector2(12.0 * u, 4.0 * u), hc + Vector2(16.0 * u, 4.0 * u), hc + Vector2(17.0 * u, 9.0 * u), hc + Vector2(14.0 * u, 11.0 * u)]), cc, 1.0 * u)
		"baron":
			_ell(hc + Vector2(-21.0 * u, -2.0 * u), 3.0 * u, 7.0 * u, Color(0.95, 0.95, 0.95))
			_ell(hc + Vector2(21.0 * u, -2.0 * u), 3.0 * u, 7.0 * u, Color(0.95, 0.95, 0.95))
			# усы
			var mg := Color(0.95, 0.85, 0.5)
			_ell(hc + Vector2(-7.0 * u, 9.0 * u), 8.0 * u, 2.5 * u, mg)
			_ell(hc + Vector2(7.0 * u, 9.0 * u), 8.0 * u, 2.5 * u, mg)
			draw_arc(hc + Vector2(-15.0 * u, 7.0 * u), 3.5 * u, 0.0, PI * 1.5, 12, mg, 1.6 * u)
			draw_arc(hc + Vector2(15.0 * u, 7.0 * u), 3.5 * u, -PI * 0.5, PI, 12, mg, 1.6 * u)
			# цилиндр
			_ell(hc + Vector2(0, -19.0 * u), 27.0 * u, 5.0 * u, Color(0.05, 0.05, 0.06))
			_rect(hc + Vector2(0, -32.0 * u), 26.0 * u, 26.0 * u, Color(0.07, 0.07, 0.09))
			_rect(hc + Vector2(0, -22.0 * u), 26.0 * u, 4.0 * u, Color(1, 0.8, 0.2))
			# монокль + цепочка
			draw_arc(hc + Vector2(8.0 * u, -4.0 * u), 6.0 * u, 0, TAU, 18, Color(1, 0.8, 0.2), 1.3 * u)
			draw_line(hc + Vector2(13.0 * u, 0), hc + Vector2(18.0 * u, 22.0 * u), Color(1, 0.8, 0.2, 0.8), 1.0 * u)
			var sp := fmod(t * 0.8, 1.0)
			SymDraw._star(self, hc + Vector2(-14.0 * u, -26.0 * u), 3.0 * u * sin(sp * PI), Color(1, 1, 0.8), Color(1, 0.8, 0.2))
	if flash > 0.0:
		draw_circle(o, 46.0 * u, Color(1, 0.2, 0.2, 0.35 * (flash / 0.5)))

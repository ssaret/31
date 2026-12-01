extends RefCounted
## Процедурная отрисовка символов слотов и мастей карт (без текстур).


static func ell(ci: CanvasItem, c: Vector2, rx: float, ry: float, col: Color, n: int = 24) -> void:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * float(i) / float(n)
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_colored_polygon(pts, col)


static func text_c(ci: CanvasItem, txt: String, c: Vector2, fs: int, col: Color, outline: Color = Color(0, 0, 0, 0), osz: int = 0) -> void:
	var font := ThemeDB.fallback_font
	var sz := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var p := Vector2(c.x - sz.x * 0.5, c.y + (font.get_ascent(fs) - font.get_descent(fs)) * 0.5)
	if osz > 0:
		ci.draw_string_outline(font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, osz, outline)
	ci.draw_string(font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


static func _heart(ci: CanvasItem, c: Vector2, r: float, col: Color, flip: bool) -> void:
	var f := -1.0 if flip else 1.0
	ell(ci, c + Vector2(-0.5 * r, -0.35 * r * f), 0.58 * r, 0.58 * r, col, 16)
	ell(ci, c + Vector2(0.5 * r, -0.35 * r * f), 0.58 * r, 0.58 * r, col, 16)
	ci.draw_colored_polygon(PackedVector2Array([
		c + Vector2(-1.03 * r, -0.1 * r * f), c + Vector2(1.03 * r, -0.1 * r * f), c + Vector2(0, 0.95 * r * f)]), col)


static func suit(ci: CanvasItem, s: int, c: Vector2, r: float, col: Color) -> void:
	match s:
		0: # пики
			_heart(ci, c + Vector2(0, 0.05 * r), r * 0.95, col, true)
			ci.draw_colored_polygon(PackedVector2Array([
				c + Vector2(-0.2 * r, 0.95 * r), c + Vector2(0, 0.1 * r), c + Vector2(0.2 * r, 0.95 * r)]), col)
		1: # червы
			_heart(ci, c + Vector2(0, -0.05 * r), r, col, false)
		2: # бубны
			ci.draw_colored_polygon(PackedVector2Array([
				c + Vector2(0, -r), c + Vector2(0.7 * r, 0), c + Vector2(0, r), c + Vector2(-0.7 * r, 0)]), col)
		_: # трефы
			ell(ci, c + Vector2(0, -0.5 * r), 0.45 * r, 0.45 * r, col, 14)
			ell(ci, c + Vector2(-0.52 * r, 0.2 * r), 0.45 * r, 0.45 * r, col, 14)
			ell(ci, c + Vector2(0.52 * r, 0.2 * r), 0.45 * r, 0.45 * r, col, 14)
			ci.draw_colored_polygon(PackedVector2Array([
				c + Vector2(-0.2 * r, 0.95 * r), c + Vector2(0, 0.1 * r), c + Vector2(0.2 * r, 0.95 * r)]), col)


static func _gem(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var top := PackedVector2Array([
		c + Vector2(-0.6 * r, -0.55 * r), c + Vector2(0.6 * r, -0.55 * r),
		c + Vector2(r, -0.1 * r), c + Vector2(-r, -0.1 * r)])
	var bot := PackedVector2Array([
		c + Vector2(-r, -0.1 * r), c + Vector2(r, -0.1 * r), c + Vector2(0, 0.95 * r)])
	ci.draw_colored_polygon(bot, col.darkened(0.25))
	ci.draw_colored_polygon(top, col.lightened(0.15))
	ci.draw_colored_polygon(PackedVector2Array([
		c + Vector2(-0.3 * r, -0.1 * r), c + Vector2(0.3 * r, -0.1 * r), c + Vector2(0, 0.95 * r)]), col)
	ci.draw_colored_polygon(PackedVector2Array([
		c + Vector2(-0.6 * r, -0.5 * r), c + Vector2(-0.2 * r, -0.5 * r), c + Vector2(-0.5 * r, -0.15 * r)]), Color(1, 1, 1, 0.55))
	ci.draw_polyline(PackedVector2Array([
		c + Vector2(-0.6 * r, -0.55 * r), c + Vector2(0.6 * r, -0.55 * r), c + Vector2(r, -0.1 * r),
		c + Vector2(0, 0.95 * r), c + Vector2(-r, -0.1 * r), c + Vector2(-0.6 * r, -0.55 * r)]), Color(1, 1, 1, 0.5), 1.2)


static func _star(ci: CanvasItem, c: Vector2, r: float, col: Color, edge: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + TAU * float(i) / 10.0
		var rr := r if i % 2 == 0 else r * 0.45
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	ci.draw_colored_polygon(pts, col)
	pts.append(pts[0])
	ci.draw_polyline(pts, edge, 1.5)


static func symbol(ci: CanvasItem, id: String, rect: Rect2) -> void:
	var c := rect.get_center()
	var r := minf(rect.size.x, rect.size.y) * 0.42
	match id:
		"seven":
			text_c(ci, "7", c, int(r * 2.3), Color(1, 0.15, 0.15), Color(0.3, 0, 0), 6)
		"bar":
			ci.draw_rect(Rect2(c - Vector2(r, r * 0.5), Vector2(r * 2, r)), Color(0.08, 0.08, 0.1))
			ci.draw_rect(Rect2(c - Vector2(r, r * 0.5), Vector2(r * 2, r)), Color(1, 1, 1), false, 1.5)
			text_c(ci, "BAR", c, int(r * 0.8), Color(1, 1, 1))
		"bell":
			ell(ci, c + Vector2(0, -0.15 * r), 0.7 * r, 0.7 * r, Color(1, 0.8, 0.2))
			ci.draw_colored_polygon(PackedVector2Array([
				c + Vector2(-0.7 * r, -0.1 * r), c + Vector2(0.7 * r, -0.1 * r),
				c + Vector2(r, 0.55 * r), c + Vector2(-r, 0.55 * r)]), Color(1, 0.75, 0.15))
			ell(ci, c + Vector2(0, 0.7 * r), 0.2 * r, 0.2 * r, Color(0.7, 0.45, 0.05))
			ell(ci, c + Vector2(-0.25 * r, -0.4 * r), 0.15 * r, 0.25 * r, Color(1, 1, 1, 0.5))
		"cherry":
			ci.draw_line(c + Vector2(-0.45 * r, 0.4 * r), c + Vector2(0.15 * r, -0.85 * r), Color(0.3, 0.6, 0.2), 2.0)
			ci.draw_line(c + Vector2(0.5 * r, 0.5 * r), c + Vector2(0.15 * r, -0.85 * r), Color(0.3, 0.6, 0.2), 2.0)
			ell(ci, c + Vector2(-0.45 * r, 0.45 * r), 0.45 * r, 0.45 * r, Color(0.9, 0.05, 0.1))
			ell(ci, c + Vector2(0.5 * r, 0.55 * r), 0.45 * r, 0.45 * r, Color(0.85, 0.05, 0.1))
			ell(ci, c + Vector2(-0.6 * r, 0.3 * r), 0.12 * r, 0.12 * r, Color(1, 1, 1, 0.7))
			ci.draw_colored_polygon(PackedVector2Array([
				c + Vector2(0.15 * r, -0.85 * r), c + Vector2(0.8 * r, -0.9 * r), c + Vector2(0.4 * r, -0.5 * r)]), Color(0.2, 0.7, 0.2))
		"lemon":
			ell(ci, c, 0.95 * r, 0.65 * r, Color(1, 0.92, 0.15))
			ell(ci, c + Vector2(-0.3 * r, -0.2 * r), 0.3 * r, 0.15 * r, Color(1, 1, 0.8, 0.6))
		"star":
			_star(ci, c, r, Color(1, 0.85, 0.15), Color(0.8, 0.4, 0.0))
		"bolt":
			ci.draw_colored_polygon(PackedVector2Array([
				c + Vector2(0.15 * r, -r), c + Vector2(-0.6 * r, 0.1 * r), c + Vector2(-0.05 * r, 0.1 * r),
				c + Vector2(-0.2 * r, r), c + Vector2(0.65 * r, -0.2 * r), c + Vector2(0.1 * r, -0.2 * r)]), Color(0.3, 1, 1))
		"ring":
			ci.draw_arc(c, r * 0.7, 0, TAU, 32, Color(1, 0.2, 0.85), r * 0.35, true)
			ci.draw_arc(c, r * 0.7, 0, TAU, 32, Color(1, 0.8, 1, 0.6), r * 0.1, true)
		"tri":
			var t := PackedVector2Array([c + Vector2(0, -0.9 * r), c + Vector2(0.9 * r, 0.7 * r), c + Vector2(-0.9 * r, 0.7 * r)])
			ci.draw_colored_polygon(t, Color(0.6, 0.3, 1))
			t.append(t[0])
			ci.draw_polyline(t, Color(0.9, 0.8, 1), 2.0)
		"gem_c", "gem_cyan":
			_gem(ci, c, r, Color(0.2, 0.85, 1))
		"gem_p":
			_gem(ci, c, r, Color(0.8, 0.3, 1))
		"gem_r":
			_gem(ci, c, r, Color(1, 0.2, 0.25))
		"gem_g":
			_gem(ci, c, r, Color(0.2, 0.9, 0.4))
		"gem_b":
			_gem(ci, c, r, Color(0.25, 0.45, 1))
		"gem_y":
			_gem(ci, c, r, Color(1, 0.85, 0.2))
		"diamond":
			_gem(ci, c, r, Color(0.85, 0.98, 1))
		"crown":
			ci.draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r, 0.6 * r), c + Vector2(-r, -0.6 * r), c + Vector2(-0.5 * r, 0.0),
				c + Vector2(0, -0.9 * r), c + Vector2(0.5 * r, 0.0), c + Vector2(r, -0.6 * r), c + Vector2(r, 0.6 * r)]), Color(1, 0.8, 0.15))
			ci.draw_rect(Rect2(c + Vector2(-r, 0.35 * r), Vector2(2 * r, 0.25 * r)), Color(0.8, 0.55, 0.05))
			ell(ci, c + Vector2(0, -0.9 * r), 0.15 * r, 0.15 * r, Color(1, 0.2, 0.3))
		"skull":
			ell(ci, c + Vector2(0, -0.1 * r), 0.8 * r, 0.75 * r, Color(0.95, 0.95, 0.9))
			ci.draw_rect(Rect2(c + Vector2(-0.4 * r, 0.4 * r), Vector2(0.8 * r, 0.5 * r)), Color(0.95, 0.95, 0.9))
			ell(ci, c + Vector2(-0.3 * r, -0.1 * r), 0.22 * r, 0.25 * r, Color(0.05, 0.05, 0.05))
			ell(ci, c + Vector2(0.3 * r, -0.1 * r), 0.22 * r, 0.25 * r, Color(0.05, 0.05, 0.05))
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, 0.1 * r), c + Vector2(-0.1 * r, 0.3 * r), c + Vector2(0.1 * r, 0.3 * r)]), Color(0.1, 0.1, 0.1))
		"coin":
			ell(ci, c, 0.85 * r, 0.85 * r, Color(1, 0.8, 0.15))
			ci.draw_arc(c, 0.65 * r, 0, TAU, 24, Color(0.75, 0.5, 0.05), 2.0, true)
			text_c(ci, "$", c, int(r * 1.1), Color(0.7, 0.45, 0.05))
		"chest":
			ci.draw_rect(Rect2(c + Vector2(-0.9 * r, -0.2 * r), Vector2(1.8 * r, 0.9 * r)), Color(0.5, 0.28, 0.1))
			ell(ci, c + Vector2(0, -0.2 * r), 0.9 * r, 0.5 * r, Color(0.62, 0.35, 0.12))
			ci.draw_rect(Rect2(c + Vector2(-0.12 * r, -0.65 * r), Vector2(0.24 * r, 1.35 * r)), Color(1, 0.8, 0.2))
			ell(ci, c + Vector2(0, 0.1 * r), 0.15 * r, 0.15 * r, Color(0.2, 0.1, 0.0))
		"cutlass":
			ci.draw_line(c + Vector2(-0.8 * r, 0.8 * r), c + Vector2(0.8 * r, -0.8 * r), Color(0.85, 0.9, 1), 0.28 * r)
			ci.draw_line(c + Vector2(-0.8 * r, 0.8 * r), c + Vector2(-0.45 * r, 0.45 * r), Color(0.5, 0.3, 0.1), 0.34 * r)
			ci.draw_line(c + Vector2(-0.65 * r, 0.25 * r), c + Vector2(-0.25 * r, 0.65 * r), Color(1, 0.8, 0.2), 0.16 * r)
		"bottle":
			ci.draw_rect(Rect2(c + Vector2(-0.4 * r, -0.2 * r), Vector2(0.8 * r, 1.0 * r)), Color(0.15, 0.6, 0.3))
			ci.draw_rect(Rect2(c + Vector2(-0.15 * r, -0.8 * r), Vector2(0.3 * r, 0.65 * r)), Color(0.2, 0.7, 0.35))
			ci.draw_rect(Rect2(c + Vector2(-0.17 * r, -0.95 * r), Vector2(0.34 * r, 0.2 * r)), Color(0.55, 0.35, 0.15))
			ci.draw_rect(Rect2(c + Vector2(-0.25 * r, 0.1 * r), Vector2(0.5 * r, 0.35 * r)), Color(0.95, 0.9, 0.7))
		"ankh":
			ci.draw_arc(c + Vector2(0, -0.45 * r), 0.42 * r, 0, TAU, 20, Color(1, 0.82, 0.2), 0.2 * r, true)
			ci.draw_line(c + Vector2(0, -0.03 * r), c + Vector2(0, 0.95 * r), Color(1, 0.82, 0.2), 0.22 * r)
			ci.draw_line(c + Vector2(-0.55 * r, 0.25 * r), c + Vector2(0.55 * r, 0.25 * r), Color(1, 0.82, 0.2), 0.22 * r)
		"eye":
			ell(ci, c, r, 0.5 * r, Color(0.95, 0.95, 0.9))
			ell(ci, c, 0.32 * r, 0.32 * r, Color(0.1, 0.4, 0.8))
			ell(ci, c, 0.14 * r, 0.14 * r, Color(0, 0, 0))
			ci.draw_line(c + Vector2(r, 0), c + Vector2(1.2 * r, 0.3 * r), Color(0.1, 0.1, 0.2), 2.0)
		"scarab":
			ell(ci, c + Vector2(0, 0.1 * r), 0.65 * r, 0.8 * r, Color(0.1, 0.65, 0.65))
			ell(ci, c + Vector2(0, -0.75 * r), 0.3 * r, 0.22 * r, Color(0.05, 0.4, 0.45))
			ci.draw_line(c + Vector2(0, -0.6 * r), c + Vector2(0, 0.9 * r), Color(0.9, 0.8, 0.3), 1.5)
			for k in 3:
				var y := (-0.3 + 0.4 * float(k)) * r
				ci.draw_line(c + Vector2(-0.6 * r, y), c + Vector2(-r, y + 0.15 * r), Color(0.9, 0.8, 0.3), 1.5)
				ci.draw_line(c + Vector2(0.6 * r, y), c + Vector2(r, y + 0.15 * r), Color(0.9, 0.8, 0.3), 1.5)
		"pyramid":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -0.9 * r), c + Vector2(r, 0.8 * r), c + Vector2(-r, 0.8 * r)]), Color(0.95, 0.75, 0.3))
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -0.9 * r), c + Vector2(r, 0.8 * r), c + Vector2(0.1 * r, 0.8 * r)]), Color(0.75, 0.55, 0.2))
		"sun":
			for k in 8:
				var a := TAU * float(k) / 8.0
				ci.draw_line(c + Vector2(cos(a), sin(a)) * 0.6 * r, c + Vector2(cos(a), sin(a)) * r, Color(1, 0.6, 0.1), 3.0)
			ell(ci, c, 0.55 * r, 0.55 * r, Color(1, 0.75, 0.15))
		"wild":
			_star(ci, c, r * 0.95, Color(0.15, 0.95, 1.0), Color(0.85, 1.0, 1.0))
			text_c(ci, "W", c, int(r * 1.0), Color(0.02, 0.12, 0.2))
		"scatter", "book":
			ci.draw_rect(Rect2(c - Vector2(r * 0.62, r * 0.78), Vector2(r * 1.24, r * 1.56)), Color(0.42, 0.08, 0.18))
			ci.draw_rect(Rect2(c - Vector2(r * 0.48, r * 0.62), Vector2(r * 0.96, r * 1.24)), Color(0.94, 0.72, 0.26), false, 2.0)
			text_c(ci, "B", c, int(r * 1.25), Color(0.45, 0.08, 0.12))
		"mystery":
			ell(ci, c, r * 0.85, r * 0.85, Color(0.45, 0.18, 0.85))
			ell(ci, c, r * 0.63, r * 0.63, Color(0.12, 0.05, 0.28))
			text_c(ci, "?", c, int(r * 1.6), Color(1.0, 0.9, 0.35))
		"jackpot":
			_star(ci, c, r, Color(1.0, 0.76, 0.08), Color(1.0, 0.95, 0.65))
			text_c(ci, "J", c, int(r * 1.05), Color(0.5, 0.12, 0.02))
		"dragon":
			ell(ci, c, r * 0.76, r * 0.66, Color(0.85, 0.18, 0.12))
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r, -0.1 * r), c + Vector2(-0.2 * r, -r), c + Vector2(0.2 * r, -0.25 * r)]), Color(1.0, 0.55, 0.08))
			ell(ci, c + Vector2(0.28 * r, -0.16 * r), 0.1 * r, 0.1 * r, Color(1, 1, 0.7))
		"portal":
			ell(ci, c, r * 0.78, r * 0.78, Color(0.15, 0.75, 1.0, 0.35))
			ci.draw_arc(c, r * 0.78, 0.0, TAU, 32, Color(0.5, 0.9, 1.0), maxf(1.0, r * 0.16), true)
			text_c(ci, "X", c, int(r * 1.2), Color(1, 1, 1))
		_:
			ell(ci, c, 0.6 * r, 0.6 * r, Color(0.7, 0.7, 0.7))

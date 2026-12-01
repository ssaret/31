extends Control
## Лёгкий процедурный слой ночного VIP-клуба.
## Рисуется в 2D без текстур и частиц GPU; частота обновления ограничена 30 Гц.

var style := 0
var variant := 0
var _clock := 0.0
var _redraw_accum := 0.0

const REDRAW_INTERVAL := 1.0 / 30.0
const NOTE_PATHS := [
	Vector2(0.18, 0.28), Vector2(0.34, 0.16), Vector2(0.67, 0.25),
	Vector2(0.79, 0.43), Vector2(0.47, 0.11), Vector2(0.13, 0.52),
]
const NOTE_SPEEDS := [0.018, 0.013, 0.021, 0.016, 0.011, 0.014]
const SMOKE_ORIGINS := [Vector2(0.075, 0.43), Vector2(0.91, 0.32), Vector2(0.72, 0.14)]


func configure(p_style: int, p_variant: int = 0) -> void:
	style = clampi(p_style, 0, 3)
	variant = clampi(p_variant, 0, 4)
	queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	set_process(true)


func _process(delta: float) -> void:
	_clock += delta
	_redraw_accum += delta
	if _redraw_accum >= REDRAW_INTERVAL:
		_redraw_accum = fmod(_redraw_accum, REDRAW_INTERVAL)
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 8.0 or h < 8.0:
		return

	var accent := _accent_color()
	var secondary := _secondary_color()
	var pulse := 0.72 + 0.28 * sin(_clock * 1.7)
	var min_side := minf(w, h)
	var unit := clampf(min_side / 400.0, 0.65, 1.45)

	# Мягкие прожекторы направлены к краям поля и не перекрывают центральную игру.
	_draw_beam(Vector2(w * 0.12, -h * 0.04), Vector2(w * 0.02, h * 0.7), accent, 0.07 * pulse)
	_draw_beam(Vector2(w * 0.88, -h * 0.03), Vector2(w * 0.96, h * 0.68), secondary, 0.065 * (1.0 - pulse * 0.35))
	_draw_beam(Vector2(w * (0.34 + 0.04 * sin(_clock * 0.28)), 0.0), Vector2(w * 0.45, h * 0.53), accent, 0.022)

	# Декоративная архитектура клуба — тонкие линии вдоль окружности.
	_draw_architecture(w, h, accent, unit)

	# Персонажи стоят только по краям. Центр остаётся чистым под интерфейсом.
	_draw_guard(Vector2(w * 0.035, h * 0.79), unit * 0.92, 0.22)
	_draw_dancer(Vector2(w * 0.855, h * 0.70), unit * 0.64, 0.115, sin(_clock * 1.3))
	_draw_hostess(Vector2(w * 0.955, h * 0.79), unit * 0.88, 0.19, sin(_clock * 1.4) * 0.035)
	if style >= 2:
		_draw_dealer(Vector2(w * 0.50, h * 1.035), unit * 0.70, 0.075)

	# Вертикальная хромированная стойка и мягкий контровой свет.
	var pole_x := w * 0.91
	draw_line(Vector2(pole_x, h * 0.22), Vector2(pole_x + 2.0 * unit, h * 0.83), Color(0.82, 0.91, 1.0, 0.18), 2.0 * unit, true)
	draw_line(Vector2(pole_x - 1.0 * unit, h * 0.22), Vector2(pole_x + 1.0 * unit, h * 0.83), Color(1.0, 1.0, 1.0, 0.08), 1.0 * unit, true)

	_draw_smoke(w, h, unit, secondary)
	_draw_banknotes(w, h, unit, accent)
	_draw_lights(w, h, accent, secondary, pulse)


func _accent_color() -> Color:
	match variant:
		0:
			return Color(1.0, 0.73, 0.29)
		1:
			return Color(0.18, 0.91, 1.0)
		2:
			return Color(1.0, 0.25, 0.48)
		3:
			return Color(0.66, 0.48, 1.0)
		_:
			return Color(1.0, 0.83, 0.43)


func _secondary_color() -> Color:
	match style:
		0:
			return Color(0.17, 0.86, 0.56)
		1:
			return Color(1.0, 0.18, 0.64)
		2:
			return Color(1.0, 0.45, 0.24)
		_:
			return Color(0.22, 0.72, 1.0)


func _draw_beam(origin: Vector2, target: Vector2, color: Color, alpha: float) -> void:
	var direction := (target - origin).normalized()
	var normal := Vector2(-direction.y, direction.x)
	var length := origin.distance_to(target)
	var width := length * 0.17
	var points := PackedVector2Array([
		origin - normal * 2.0,
		origin + normal * 2.0,
		target + normal * width,
		target - normal * width,
	])
	draw_colored_polygon(points, Color(color.r, color.g, color.b, alpha))


func _draw_architecture(w: float, h: float, accent: Color, unit: float) -> void:
	var top_y := h * 0.09
	var side_alpha := 0.09
	draw_arc(Vector2(w * 0.5, h * 0.07), w * 0.48, 0.10, PI - 0.10, 36, Color(accent.r, accent.g, accent.b, side_alpha), 1.2 * unit, true)
	draw_line(Vector2(w * 0.03, top_y), Vector2(w * 0.20, top_y + 4.0 * unit), Color(accent.r, accent.g, accent.b, 0.11), 1.0 * unit, true)
	draw_line(Vector2(w * 0.80, top_y + 4.0 * unit), Vector2(w * 0.97, top_y), Color(accent.r, accent.g, accent.b, 0.11), 1.0 * unit, true)
	for i in 4:
		var x := w * (0.12 + float(i) * 0.255)
		var blink := 0.45 + 0.55 * sin(_clock * (1.8 + float(i) * 0.18) + float(i))
		draw_circle(Vector2(x, top_y), 1.5 * unit, Color(accent.r, accent.g, accent.b, 0.16 * blink))


func _draw_guard(origin: Vector2, scale_value: float, alpha: float) -> void:
	var s := scale_value
	var c := Color(0.025, 0.035, 0.065, alpha)
	var suit_light := Color(0.12, 0.15, 0.21, alpha * 0.78)
	# Широкие плечи и пиджак.
	draw_colored_polygon(PackedVector2Array([
		origin + Vector2(-31, -7) * s, origin + Vector2(-22, -24) * s,
		origin + Vector2(0, -29) * s, origin + Vector2(22, -24) * s,
		origin + Vector2(32, -7) * s, origin + Vector2(27, 38) * s,
		origin + Vector2(-27, 38) * s,
	]), c)
	draw_colored_polygon(PackedVector2Array([
		origin + Vector2(-10, -25) * s, origin + Vector2(0, -12) * s,
		origin + Vector2(10, -25) * s, origin + Vector2(5, 25) * s,
		origin + Vector2(-5, 25) * s,
	]), suit_light)
	# Голова, волосы и очки.
	draw_circle(origin + Vector2(0, -48) * s, 16.0 * s, Color(0.18, 0.12, 0.105, alpha))
	draw_arc(origin + Vector2(0, -51) * s, 16.0 * s, PI, TAU, 18, Color(0.01, 0.015, 0.025, alpha), 7.0 * s, true)
	draw_rect(Rect2(origin + Vector2(-13, -52) * s, Vector2(26, 5) * s), Color(0.015, 0.02, 0.035, alpha))
	draw_circle(origin + Vector2(13, -45) * s, 2.2 * s, Color(0.2, 0.9, 1.0, alpha * 0.75))
	draw_line(origin + Vector2(0, -10) * s, origin + Vector2(0, 25) * s, Color(0.8, 0.12, 0.18, alpha * 0.72), 2.0 * s, true)


func _draw_hostess(origin: Vector2, scale_value: float, alpha: float, sway: float) -> void:
	var s := scale_value
	var skin := Color(0.62, 0.38, 0.32, alpha)
	var dress := Color(0.045, 0.018, 0.075, alpha)
	var hair := Color(0.035, 0.018, 0.055, alpha)
	var shift := sway * 16.0 * s
	# Ноги и вечернее платье — цельный графичный силуэт, без мелких деталей.
	draw_line(origin + Vector2(-7, 21) * s, origin + Vector2(-12 + shift, 65) * s, Color(0.12, 0.08, 0.15, alpha), 7.0 * s, true)
	draw_line(origin + Vector2(7, 21) * s, origin + Vector2(12 + shift, 65) * s, Color(0.12, 0.08, 0.15, alpha), 7.0 * s, true)
	draw_line(origin + Vector2(-12 + shift, 65) * s, origin + Vector2(-19 + shift, 67) * s, Color(0.025, 0.02, 0.04, alpha), 4.0 * s, true)
	draw_line(origin + Vector2(12 + shift, 65) * s, origin + Vector2(19 + shift, 67) * s, Color(0.025, 0.02, 0.04, alpha), 4.0 * s, true)
	draw_colored_polygon(PackedVector2Array([
		origin + Vector2(-12, -4) * s + Vector2(shift, 0.0),
		origin + Vector2(12, -4) * s + Vector2(shift, 0.0),
		origin + Vector2(20, 35) * s + Vector2(shift, 0.0),
		origin + Vector2(-19, 35) * s + Vector2(shift, 0.0),
	]), dress)
	# Руки и шея.
	draw_line(origin + Vector2(-12, -3) * s, origin + Vector2(-25 + shift, 18) * s, skin, 5.0 * s, true)
	draw_line(origin + Vector2(12, -3) * s, origin + Vector2(25 + shift, 13) * s, skin, 5.0 * s, true)
	draw_rect(Rect2(origin + Vector2(-4, -18) * s, Vector2(8, 12) * s), skin)
	# Голова, длинные волосы, контур лица.
	draw_circle(origin + Vector2(0, -35) * s, 13.0 * s, skin)
	draw_colored_polygon(PackedVector2Array([
		origin + Vector2(-14, -35) * s, origin + Vector2(-12, -52) * s,
		origin + Vector2(1, -57) * s, origin + Vector2(14, -45) * s,
		origin + Vector2(13, -18) * s, origin + Vector2(8, -24) * s,
		origin + Vector2(8, -43) * s, origin + Vector2(-7, -45) * s,
		origin + Vector2(-8, -21) * s, origin + Vector2(-15, -15) * s,
	]), hair)
	draw_line(origin + Vector2(4, -34) * s, origin + Vector2(8, -34) * s, Color(1.0, 0.86, 0.82, alpha * 0.8), 1.2 * s, true)
	draw_circle(origin + Vector2(11, -37) * s, 1.5 * s, Color(1.0, 0.75, 0.2, alpha * 0.85))
	draw_line(origin + Vector2(-7, 3) * s, origin + Vector2(7, 3) * s, Color(1.0, 0.15, 0.52, alpha * 0.65), 1.4 * s, true)


func _draw_dancer(origin: Vector2, scale_value: float, alpha: float, phase: float) -> void:
	var s := scale_value
	var skin := Color(0.58, 0.34, 0.30, alpha)
	var suit := Color(0.035, 0.018, 0.075, alpha)
	var bend := sin(phase) * 5.0 * s
	# Поза у стойки: одна рука поднята к хромированной трубе, вторая отведена.
	draw_line(origin + Vector2(-5, 15) * s, origin + Vector2(-13 + bend, 55) * s, Color(0.08, 0.035, 0.12, alpha), 5.0 * s, true)
	draw_line(origin + Vector2(5, 15) * s, origin + Vector2(12 - bend, 55) * s, Color(0.08, 0.035, 0.12, alpha), 5.0 * s, true)
	draw_colored_polygon(PackedVector2Array([
		origin + Vector2(-9, -11) * s, origin + Vector2(9, -11) * s,
		origin + Vector2(13, 23) * s, origin + Vector2(-13, 23) * s,
	]), suit)
	draw_line(origin + Vector2(8, -7) * s, origin + Vector2(23, -34) * s, skin, 3.6 * s, true)
	draw_line(origin + Vector2(-8, -7) * s, origin + Vector2(-25, -16 + bend) * s, skin, 3.6 * s, true)
	draw_line(origin + Vector2(23, -34) * s, origin + Vector2(31, -50) * s, skin, 2.8 * s, true)
	draw_circle(origin + Vector2(0, -29) * s, 10.0 * s, skin)
	draw_arc(origin + Vector2(0, -32) * s, 10.5 * s, PI, TAU, 16, Color(0.025, 0.01, 0.045, alpha), 5.0 * s, true)
	draw_line(origin + Vector2(-5, 23) * s, origin + Vector2(5, 23) * s, Color(1.0, 0.16, 0.52, alpha * 0.65), 1.2 * s, true)


func _draw_dealer(origin: Vector2, scale_value: float, alpha: float) -> void:
	var s := scale_value
	draw_colored_polygon(PackedVector2Array([
		origin + Vector2(-34, 0) * s, origin + Vector2(-24, -27) * s,
		origin + Vector2(24, -27) * s, origin + Vector2(34, 0) * s,
	]), Color(0.025, 0.02, 0.045, alpha))
	draw_colored_polygon(PackedVector2Array([
		origin + Vector2(-8, -28) * s, origin + Vector2(0, -16) * s,
		origin + Vector2(8, -28) * s, origin + Vector2(0, -3) * s,
	]), Color(0.75, 0.12, 0.22, alpha * 0.85))
	draw_circle(origin + Vector2(0, -42) * s, 13.0 * s, Color(0.34, 0.21, 0.17, alpha))
	draw_arc(origin + Vector2(0, -47) * s, 14.0 * s, PI, TAU, 18, Color(0.015, 0.015, 0.025, alpha), 5.0 * s, true)


func _draw_smoke(w: float, h: float, unit: float, color: Color) -> void:
	for origin_uv in SMOKE_ORIGINS:
		var origin := Vector2(origin_uv.x * w, origin_uv.y * h)
		for i in 3:
			var phase := fposmod(_clock * (0.12 + float(i) * 0.025) + float(i) * 0.31 + origin_uv.x, 1.0)
			var drift := sin(_clock * 0.45 + float(i) * 1.7) * 5.0 * unit
			var radius := (3.0 + phase * 8.0) * unit
			var p := origin + Vector2(drift, -phase * 34.0 * unit)
			draw_circle(p, radius, Color(0.72, 0.78, 0.9, 0.035 * (1.0 - phase)))
			draw_arc(p, radius, 0.0, TAU, 14, Color(color.r, color.g, color.b, 0.045 * (1.0 - phase)), 0.8 * unit, true)


func _draw_banknotes(w: float, h: float, unit: float, accent: Color) -> void:
	for i in NOTE_PATHS.size():
		var base: Vector2 = NOTE_PATHS[i]
		var drift: float = _clock * float(NOTE_SPEEDS[i])
		var x := fposmod(base.x + sin(_clock * 0.36 + float(i)) * 0.025, 0.92) + 0.04
		var y := fposmod(base.y + drift, 0.78) + 0.08
		var center := Vector2(x * w, y * h)
		var angle := sin(_clock * 0.8 + float(i) * 1.9) * 0.38
		var width := (8.0 + float(i % 3) * 2.0) * unit
		var height := width * 0.54
		var local := PackedVector2Array([
			Vector2(-width, -height), Vector2(width, -height),
			Vector2(width, height), Vector2(-width, height),
		])
		for p in local.size():
			local[p] = center + local[p].rotated(angle)
		draw_colored_polygon(local, Color(0.12, 0.5, 0.28, 0.11))
		draw_polyline(PackedVector2Array([
			center + Vector2(-width * 0.72, 0).rotated(angle),
			center + Vector2(width * 0.72, 0).rotated(angle),
		]), Color(accent.r, accent.g, accent.b, 0.12), 0.8 * unit, true)
		draw_circle(center, 1.8 * unit, Color(1.0, 0.88, 0.52, 0.13))


func _draw_lights(w: float, h: float, accent: Color, secondary: Color, pulse: float) -> void:
	for i in 5:
		var phase := _clock * (0.65 + float(i) * 0.07) + float(i) * 1.4
		var x := w * (0.08 + float(i) * 0.205) + sin(phase) * 3.0
		var y := h * (0.12 + float(i % 2) * 0.045)
		var c := accent if i % 2 == 0 else secondary
		var strength := 0.12 + 0.08 * (0.5 + 0.5 * sin(phase)) * pulse
		draw_circle(Vector2(x, y), 2.2, Color(c.r, c.g, c.b, strength))
		draw_circle(Vector2(x, y), 5.5, Color(c.r, c.g, c.b, strength * 0.18))

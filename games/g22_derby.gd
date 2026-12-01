extends "res://scripts/base_game.gd"
## 22. Pixel Derby: забег 4 бегунов, обгоны, рывок на финише. Ставка на бегуна = нажми кнопку с коэффициентом.

const COLORS := [Color(1, 0.3, 0.3), Color(0.3, 0.7, 1), Color(0.4, 1, 0.5), Color(1, 0.85, 0.2)]

class Track extends Control:
	signal finished_race
	var running := false
	var t := 0.0
	var times: Array = [8.0, 8.5, 9.0, 9.5]
	var phases: Array = [0.0, 1.0, 2.0, 3.0]
	var progress: Array = [0.0, 0.0, 0.0, 0.0]
	var picked := -1
	var done_t := 0.0
	const COLS := [Color(1, 0.3, 0.3), Color(0.3, 0.7, 1), Color(0.4, 1, 0.5), Color(1, 0.85, 0.2)]

	func start(tms: Array) -> void:
		times = tms
		for i in 4:
			phases[i] = randf() * TAU
			progress[i] = 0.0
		t = 0.0
		done_t = 0.0
		running = true

	func _process(d: float) -> void:
		if running:
			t += d
			var all_done := true
			for i in 4:
				var u := clampf(t / float(times[i]), 0.0, 1.0)
				progress[i] = u + 0.07 * sin(3.0 * PI * u + float(phases[i])) * (1.0 - u)
				if u < 1.0:
					all_done = false
			if all_done:
				running = false
				finished_race.emit()
		queue_redraw()

	func _draw() -> void:
		var acc: Color = GameState.pal()["accent"]
		var lane_h := size.y / 4.0
		var x0 := 10.0
		var x1 := size.x - 18.0
		for i in 4:
			var y := lane_h * float(i)
			draw_rect(Rect2(0, y, size.x, lane_h), Color(0.12, 0.3, 0.12) if i % 2 == 0 else Color(0.1, 0.26, 0.1))
			var px := x0 + (x1 - x0) * clampf(progress[i], 0.0, 1.0)
			var cy := y + lane_h * 0.5
			var col: Color = COLS[i]
			var leg := sin(t * 22.0 + float(i)) * 3.0 if running and progress[i] < 1.0 else 0.0
			draw_rect(Rect2(px - 5, cy - 6, 10, 9), col)
			draw_rect(Rect2(px + 2, cy - 11, 6, 6), Color(0.95, 0.8, 0.65))
			draw_rect(Rect2(px - 4, cy + 3, 3, 5 + leg), col.darkened(0.3))
			draw_rect(Rect2(px + 1, cy + 3, 3, 5 - leg), col.darkened(0.3))
			draw_string(ThemeDB.fallback_font, Vector2(px - 3, cy - 9), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1, 1, 1))
			if picked == i:
				draw_arc(Vector2(px, cy), 11.0, 0, TAU, 14, acc, 1.5)
		# финиш
		for k in 8:
			draw_rect(Rect2(x1 + 8, float(k) * size.y / 8.0, 6, size.y / 8.0), Color(1, 1, 1) if k % 2 == 0 else Color(0, 0, 0))

var track: Control
var odds: Array = [3.0, 3.0, 3.0, 3.0]
var probs: Array = [0.25, 0.25, 0.25, 0.25]
var racing := false


func _configure() -> void:
	title_text = "Pixel Derby"


func build_field(f: Control) -> void:
	track = Track.new()
	track.set_anchors_preset(Control.PRESET_FULL_RECT)
	track.offset_top = 16
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.add_child(track)
	_new_odds()
	_buttons()


func _new_odds() -> void:
	var base := [0.4, 0.28, 0.2, 0.12]
	base.shuffle()
	probs = base
	for i in 4:
		odds[i] = snappedf(0.95 / float(probs[i]), 0.1)


func _buttons() -> void:
	clear_actions()
	for i in 4:
		var idx := i
		var b := add_action("%d: x%.1f" % [i + 1, odds[i]], func(): _race(idx), (COLORS[i] as Color).darkened(0.5))
		b.add_theme_font_size_override("font_size", 11)


func _race(pick: int) -> void:
	if racing or busy or not take_bet():
		return
	racing = true
	track.picked = pick
	clear_actions()
	# победитель выбирается по вероятностям, остальные финишируют позже
	var r := randf()
	var winner := 0
	var acc := 0.0
	for i in 4:
		acc += float(probs[i])
		if r <= acc:
			winner = i
			break
	var times: Array = [0.0, 0.0, 0.0, 0.0]
	var base := 7.5
	for i in 4:
		times[i] = base + randf_range(0.35, 1.6) if i != winner else base
	Sfx.sfx("whoosh")
	track.start(times)
	await track.finished_race
	toast("Победил бегун %d!" % (winner + 1), COLORS[winner])
	if winner == pick:
		pay(GameState.money_round(bet * float(odds[pick])), "x%.1f" % odds[pick])
	else:
		lose_fx("Бегун %d не пришёл первым" % (pick + 1))
	await wait(1.6)
	racing = false
	track.picked = -1
	for i in 4:
		track.progress[i] = 0.0
	_new_odds()
	end_round()
	_buttons()

extends "res://scripts/base_game.gd"
## 9. Сапёр: 4x4, кристаллы и бомбы, «Забрать выигрыш» в любой момент.

class Cell extends Control:
	signal tapped
	var state := 0 # 0 закрыта, 1 кристалл, 2 бомба
	var dim := false

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			tapped.emit()

	func reveal(s: int, dimmed: bool = false) -> void:
		state = s
		dim = dimmed
		pivot_offset = size * 0.5
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector2(1.15, 1.15), 0.08)
		tw.tween_property(self, "scale", Vector2.ONE, 0.1)
		queue_redraw()

	func _draw() -> void:
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(8)
		sb.set_border_width_all(2)
		sb.border_color = GameState.pal()["accent"]
		sb.bg_color = Color(0.15, 0.2, 0.35) if state == 0 else (Color(0.05, 0.25, 0.3) if state == 1 else Color(0.35, 0.05, 0.05))
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.3
		var a := 0.45 if dim else 1.0
		if state == 1:
			preload("res://scripts/sym_draw.gd").symbol(self, "gem_c", Rect2(Vector2.ZERO, size).grow(-3))
			if dim:
				draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.5))
		elif state == 2:
			draw_circle(c + Vector2(0, 2), r, Color(0.1, 0.1, 0.1, a))
			draw_line(c + Vector2(r * 0.5, -r * 0.6), c + Vector2(r * 0.9, -r * 1.1), Color(0.8, 0.6, 0.3, a), 2.0)
			draw_circle(c + Vector2(r * 0.95, -r * 1.15), 3.0, Color(1, 0.6, 0.1, a))
		else:
			draw_circle(c, r * 0.3, Color(1, 1, 1, 0.15))

var cells: Array = []
var mines: Array = []
var n_mines := 3
var revealed := 0
var playing := false
var grid_box: GridContainer
var info: Label
var mine_label: Label
var cash_btn: Button


func _configure() -> void:
	title_text = "Сапёр"


func build_field(f: Control) -> void:
	var hb := HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.offset_top = 18
	hb.add_theme_constant_override("separation", 6)
	f.add_child(hb)
	grid_box = GridContainer.new()
	grid_box.columns = 4
	grid_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid_box.add_theme_constant_override("h_separation", 4)
	grid_box.add_theme_constant_override("v_separation", 4)
	hb.add_child(grid_box)
	for i in 16:
		var c := Cell.new()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
		c.custom_minimum_size = Vector2(30, 30)
		var idx := i
		c.tapped.connect(func(): _tap(idx))
		grid_box.add_child(c)
		cells.append(c)
	info = UI.label("", 12, Color(1, 0.9, 0.4))
	info.custom_minimum_size = Vector2(62, 0)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hb.add_child(info)
	_idle_ui()


func _mult_at(k: int) -> float:
	var m := 0.97
	for i in k:
		m *= float(16 - i) / float(16 - n_mines - i)
	return m


func _idle_ui() -> void:
	clear_actions()
	add_action("-", _dec_mines, Color(0.3, 0.3, 0.4))
	mine_label = UI.label("Мин: %d" % n_mines, 12)
	mine_label.custom_minimum_size = Vector2(54, 0)
	action_row.add_child(mine_label)
	add_action("+", _inc_mines, Color(0.3, 0.3, 0.4))
	add_action("СТАРТ", _start, Color(0.1, 0.5, 0.2))
	info.text = "Первый ход x%.2f" % _mult_at(1)


func _dec_mines() -> void:
	n_mines = maxi(1, n_mines - 1)
	_idle_ui()


func _inc_mines() -> void:
	n_mines = mini(10, n_mines + 1)
	_idle_ui()


func _start() -> void:
	if busy or not take_bet():
		return
	for c in cells:
		c.state = 0
		c.dim = false
		c.queue_redraw()
	var idxs := range(16)
	idxs.shuffle()
	mines = idxs.slice(0, n_mines)
	revealed = 0
	playing = true
	clear_actions()
	cash_btn = add_action("ЗАБРАТЬ", _cash, Color(0.1, 0.5, 0.2))
	cash_btn.disabled = true
	_upd_info()


func _upd_info() -> void:
	var cur := _mult_at(revealed) if revealed > 0 else 0.0
	info.text = "Сейчас x%.2f\nДальше x%.2f" % [cur, _mult_at(revealed + 1)]
	cash_btn.text = "ЗАБРАТЬ %s" % GameState.fmt(GameState.money_round(bet * cur))
	cash_btn.disabled = revealed == 0


func _tap(i: int) -> void:
	if not playing or cells[i].state != 0:
		return
	if mines.has(i):
		cells[i].reveal(2)
		playing = false
		Sfx.sfx("explode")
		Fx.shake(cam, 9.0, 0.5)
		Fx.vibrate(200)
		Fx.burst(cells[i].global_position + cells[i].size * 0.5, Color(1, 0.4, 0.1), 50, 260.0)
		_reveal_rest()
		lose_fx("БАБАХ!")
		await wait(1.2)
		_finish()
	else:
		cells[i].reveal(1)
		revealed += 1
		Sfx.sfx("gem")
		Fx.vibrate(15)
		Fx.burst(cells[i].global_position + cells[i].size * 0.5, Color(0.3, 0.9, 1), 12, 120.0)
		if revealed >= 16 - n_mines:
			_cash()
		else:
			_upd_info()


func _reveal_rest() -> void:
	for i in 16:
		if cells[i].state == 0:
			cells[i].reveal(2 if mines.has(i) else 1, true)


func _cash() -> void:
	if not playing or revealed == 0:
		return
	playing = false
	var amount := GameState.money_round(bet * _mult_at(revealed))
	_reveal_rest()
	pay(amount, "x%.2f" % _mult_at(revealed))
	await wait(1.0)
	_finish()


func _finish() -> void:
	end_round()
	_idle_ui()

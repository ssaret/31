extends "res://scripts/base_game.gd"
## 19. Мини-Кено: выбери 3 числа из 15, быстрый розыгрыш 5 шаров. Выплаты: 1 совп. x0.5, 2 - x2.5, 3 - x7.

const PAYS := [0.0, 0.5, 2.5, 7.0]

class KCell extends Control:
	signal tapped
	var n := 1
	var picked := false
	var drawn := false

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			tapped.emit()

	func refresh() -> void:
		queue_redraw()

	func _draw() -> void:
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(int(size.y * 0.3))
		sb.set_border_width_all(2)
		sb.border_color = GameState.pal()["accent"]
		var col := Color(0.15, 0.2, 0.35)
		if picked and drawn:
			col = Color(0.95, 0.75, 0.1)
		elif drawn:
			col = Color(0.55, 0.15, 0.15)
		elif picked:
			col = Color(0.2, 0.55, 0.85)
		sb.bg_color = col
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		preload("res://scripts/sym_draw.gd").text_c(self, str(n), size * 0.5, int(size.y * 0.5), Color(1, 1, 1), Color(0, 0, 0), 3)

var cells: Array = []
var picks: Array = []
var info: Label
var running := false


func _configure() -> void:
	title_text = "Мини-Кено"


func build_field(f: Control) -> void:
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_top = 16
	f.add_child(vb)
	var gc := GridContainer.new()
	gc.columns = 5
	gc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gc.add_theme_constant_override("h_separation", 5)
	gc.add_theme_constant_override("v_separation", 5)
	vb.add_child(gc)
	for i in 15:
		var c := KCell.new()
		c.n = i + 1
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
		c.custom_minimum_size = Vector2(30, 24)
		var idx := i
		c.tapped.connect(func(): _toggle(idx))
		gc.add_child(c)
		cells.append(c)
	info = UI.label("Выбери 3 числа. Выплаты: 1=x0.5, 2=x2.5, 3=x7", 11, Color(1, 0.95, 0.7))
	vb.add_child(info)
	add_action("Сброс", _reset, Color(0.3, 0.3, 0.4))
	add_action("ИГРАТЬ", _play, Color(0.1, 0.5, 0.2))


func _toggle(i: int) -> void:
	if running:
		return
	var c = cells[i]
	if c.picked:
		c.picked = false
		picks.erase(i)
	elif picks.size() < 3:
		c.picked = true
		picks.append(i)
	else:
		return
	for k in cells:
		k.drawn = false
		k.refresh()
	Sfx.sfx("click")


func _reset() -> void:
	if running:
		return
	picks.clear()
	for k in cells:
		k.picked = false
		k.drawn = false
		k.refresh()


func _play() -> void:
	if running:
		return
	if picks.size() != 3:
		toast("Выбери ровно 3 числа")
		return
	if not take_bet():
		return
	running = true
	for k in cells:
		k.drawn = false
		k.refresh()
	var pool := range(15)
	pool.shuffle()
	var hits := 0
	for j in 5:
		await wait(0.45)
		var idx: int = pool[j]
		cells[idx].drawn = true
		cells[idx].refresh()
		if picks.has(idx):
			hits += 1
			Sfx.sfx("gem")
			Fx.burst(cells[idx].global_position + cells[idx].size * 0.5, Color(1, 0.85, 0.2), 14, 150.0)
		else:
			Sfx.sfx("tick")
	await wait(0.5)
	var m: float = PAYS[hits]
	if m > 0.0:
		pay(GameState.money_round(bet * m), "%d совп." % hits)
	else:
		lose_fx("Совпадений нет")
	await wait(1.0)
	running = false
	end_round()

extends Control
## Барабан слота с переменным числом видимых строк и лёгкой инерционной анимацией.

const SymDraw := preload("res://scripts/sym_draw.gd")
const SAND := preload("res://shaders/sand.gdshader")

signal tick
signal stopped

const L := 64

var rows := 3
var active_rows := 3
var strip: Array = []
var ids: Array = []
var weights: Array = []
var spinning := false
var win_rows: Array = []
var wild_col := false
var wild_id := "wild"
var pos := 0.0:
	set(v):
		if floori(v) != floori(pos):
			tick.emit()
		pos = v
		queue_redraw()
var _glow := 0.0
var _sand: ColorRect


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(p_ids: Array, p_weights: Array, p_rows: int) -> void:
	ids = p_ids.duplicate()
	weights = p_weights.duplicate()
	rows = maxi(1, p_rows)
	active_rows = rows
	strip.clear()
	for i in L:
		strip.append(random_symbol())
	queue_redraw()


func set_active_rows(count: int) -> void:
	active_rows = clampi(count, 1, rows)
	win_rows.clear()
	queue_redraw()


func random_symbol() -> String:
	if ids.is_empty() or weights.size() != ids.size():
		return "seven"
	var total := 0.0
	for weight in weights:
		total += maxf(0.0, float(weight))
	if total <= 0.0:
		return str(ids[0])
	var roll := randf() * total
	for i in ids.size():
		roll -= maxf(0.0, float(weights[i]))
		if roll <= 0.0:
			return str(ids[i])
	return str(ids[0])


func show_grid(column: Array) -> void:
	active_rows = clampi(column.size(), 1, rows)
	var start := floori(pos)
	for row in active_rows:
		strip[posmod(start + row, L)] = str(column[row])
	queue_redraw()


func spin_to(final_column: Array, k_cells: int, duration: float) -> void:
	active_rows = clampi(final_column.size(), 1, rows)
	spinning = true
	win_rows.clear()
	wild_col = false
	var target := floorf(pos) - float(maxi(1, k_cells))
	for row in active_rows:
		strip[posmod(int(target) + row, L)] = str(final_column[row])
	var tween := create_tween()
	tween.tween_property(self, "pos", target, maxf(0.15, duration)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tween.finished
	pos = target
	spinning = false
	stopped.emit()
	queue_redraw()


func expand_wild() -> void:
	wild_col = true
	queue_redraw()
	if _sand == null:
		_sand = ColorRect.new()
		_sand.set_anchors_preset(Control.PRESET_FULL_RECT)
		_sand.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var material := ShaderMaterial.new()
		material.shader = SAND
		_sand.material = material
		add_child(_sand)
	var tween := create_tween()
	var update_progress := func(value: float) -> void:
		if is_instance_valid(_sand) and _sand.material is ShaderMaterial:
			(_sand.material as ShaderMaterial).set_shader_parameter("progress", value)
	tween.tween_method(update_progress, 0.0, 1.45, 0.9)


func flash(rows_list: Array) -> void:
	win_rows = rows_list.duplicate()
	_glow = 1.0
	var tween := create_tween().set_loops(4)
	tween.tween_property(self, "_glow", 0.2, 0.18)
	tween.tween_property(self, "_glow", 1.0, 0.18)
	tween.finished.connect(func():
		_glow = 0.0
		queue_redraw())


func _draw() -> void:
	var palette: Dictionary = GameState.pal()
	var cell_height := size.y / float(maxi(1, rows))
	var top_padding := float(rows - active_rows) * cell_height * 0.5
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.05, 0.92))
	if strip.is_empty():
		return
	var base := floori(pos)
	for visible_index in range(active_rows + (1 if spinning else 0)):
		var reel_index := base + visible_index
		var y := top_padding + (float(reel_index) - pos) * cell_height
		var symbol_id: String = str(strip[posmod(reel_index, L)])
		var rect := Rect2(0.0, y, size.x, cell_height)
		draw_rect(rect.grow(-1.0), Color(0.018, 0.02, 0.045, 0.34), true)
		draw_line(Vector2(3.0, y + 2.0), Vector2(size.x - 3.0, y + 2.0), Color(1.0, 1.0, 1.0, 0.11), 1.0, true)
		if wild_col and not spinning:
			symbol_id = wild_id
		SymDraw.symbol(self, symbol_id, rect.grow(-3.0))
		draw_line(Vector2(2.0, y + cell_height - 1.0), Vector2(size.x - 2.0, y + cell_height - 1.0), Color(0.0, 0.0, 0.0, 0.24), 1.0, true)
	if not spinning:
		for row in win_rows:
			if int(row) < active_rows:
				draw_rect(Rect2(1.0, top_padding + float(row) * cell_height + 1.0, size.x - 2.0, cell_height - 2.0), Color(1, 0.9, 0.3, 0.55 * _glow), false, 3.0)
	draw_rect(Rect2(Vector2.ZERO, size), palette["accent"], false, 2.0)
	draw_rect(Rect2(0.0, 0.0, size.x * 0.055, size.y), Color(0.0, 0.0, 0.0, 0.36))
	draw_rect(Rect2(size.x * 0.945, 0.0, size.x * 0.055, size.y), Color(0.0, 0.0, 0.0, 0.36))
	draw_line(Vector2(size.x * 0.055, 0.0), Vector2(size.x * 0.055, size.y), Color(1.0, 1.0, 1.0, 0.10), 1.0)
	draw_line(Vector2(size.x * 0.945, 0.0), Vector2(size.x * 0.945, size.y), Color(1.0, 1.0, 1.0, 0.10), 1.0)
	draw_rect(Rect2(0.0, 0.0, size.x, size.y * 0.08), Color(0, 0, 0, 0.35))
	draw_rect(Rect2(0.0, size.y * 0.92, size.x, size.y * 0.08), Color(0, 0, 0, 0.35))

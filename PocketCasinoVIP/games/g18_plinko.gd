extends "res://scripts/base_game.gd"
## Плинко для круглого дисплея: биномиальная вероятность, 8–15 рядов и настраиваемая ставка.

const DEFAULT_ROWS := 8
const MIN_ROWS := 8
const MAX_ROWS := 15
const TARGET_RTP := 0.90
const RAW_MULTIPLIERS_BY_EDGE := [10.0, 1.6, 0.45, 0.25, 0.15, 0.10, 0.08, 0.06]

class Ball extends RigidBody2D:
	var stake: float = 0.0
	var target_bin: int = 0
	var age: float = 0.0

	func _draw() -> void:
		# Тень, металлическая кромка и спекулярный блик создают объём шарика.
		draw_circle(Vector2(1.0, 1.5), 4.4, Color(0.025, 0.018, 0.008, 0.50))
		draw_circle(Vector2.ZERO, 4.2, Color(0.47, 0.25, 0.045))
		draw_circle(Vector2(-0.25, -0.35), 3.65, Color(1.0, 0.72, 0.13))
		draw_arc(Vector2.ZERO, 3.75, -2.5, 0.65, 14, Color(1.0, 0.94, 0.58, 0.82), 0.8, true)
		draw_circle(Vector2(-1.25, -1.45), 1.25, Color(1.0, 1.0, 0.94, 0.96))


class Board extends Control:
	var pins: Array = []
	var cx: float = 0.0
	var dx: float = 20.0
	var dy: float = 12.0
	var floor_y: float = 0.0
	var rows_count: int = 8
	var multipliers: Array = []

	func _draw() -> void:
		var accent: Color = GameState.pal()["accent"]
		var bin_width := dx
		for i in multipliers.size():
			var x := cx + (float(i) - float(rows_count) * 0.5) * bin_width
			var mult: float = multipliers[i]
			var color := Color(0.55, 0.12, 0.15, 0.95)
			if mult >= 2.0:
				color = Color(0.12, 0.40, 0.22, 0.98)
			elif mult >= 1.0:
				color = Color(0.44, 0.34, 0.10, 0.98)
			var bin_rect := Rect2(x - bin_width * 0.5 + 0.8, floor_y, bin_width - 1.6, size.y - floor_y)
			draw_rect(bin_rect, color)
			draw_line(bin_rect.position + Vector2(1.0, 1.0), bin_rect.position + Vector2(bin_rect.size.x - 1.0, 1.0), Color(1.0, 1.0, 1.0, 0.24), 1.0, true)
			draw_line(bin_rect.position + Vector2(1.0, bin_rect.size.y - 1.0), bin_rect.position + Vector2(bin_rect.size.x - 1.0, bin_rect.size.y - 1.0), Color(0.0, 0.0, 0.0, 0.35), 1.0, true)
			draw_string(
				ThemeDB.fallback_font,
				Vector2(x - bin_width * 0.5, floor_y + minf(13.0, size.y - floor_y - 2.0)),
				"x%s" % GameState.fmt(mult),
				HORIZONTAL_ALIGNMENT_CENTER,
				bin_width,
				8,
				Color(1.0, 1.0, 1.0)
			)
		for pin in pins:
			draw_circle(pin + Vector2(0.7, 0.8), 2.3, Color(0.0, 0.0, 0.0, 0.35))
			draw_circle(pin, 2.2, Color(0.92, 0.94, 1.0))
		var wall_x := float(rows_count + 1) * 0.5 * dx
		draw_line(Vector2(cx - wall_x, 0.0), Vector2(cx - wall_x, floor_y), accent, 2.0)
		draw_line(Vector2(cx + wall_x, 0.0), Vector2(cx + wall_x, floor_y), accent, 2.0)
		draw_line(Vector2(cx - wall_x, floor_y), Vector2(cx + wall_x, floor_y), accent, 2.0)


var rows_count: int = DEFAULT_ROWS
var board: Board
var world: Node2D
var balls: Array = []
var ready_phys: bool = false
var row_down_btn: Button
var row_up_btn: Button
var drop_btn: Button
var _round_finishing: bool = false


func _configure() -> void:
	title_text = "Плинко"


func build_field(f: Control) -> void:
	board = Board.new()
	board.set_anchors_preset(Control.PRESET_FULL_RECT)
	board.offset_top = 10.0
	board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.add_child(board)
	row_down_btn = add_action("РЯД −", _decrease_rows, Color(0.22, 0.25, 0.32))
	drop_btn = add_action("БРОСИТЬ", _drop, Color(0.10, 0.48, 0.22))
	row_up_btn = add_action("РЯД +", _increase_rows, Color(0.22, 0.25, 0.32))
	_update_row_ui()


func field_ready() -> void:
	_rebuild_board()
	ready_phys = true
	_update_row_ui()


func _decrease_rows() -> void:
	_change_rows(-1)


func _increase_rows() -> void:
	_change_rows(1)


func _change_rows(direction: int) -> void:
	if not balls.is_empty():
		toast("Дождитесь падения шаров")
		return
	var next_rows := clampi(rows_count + direction, MIN_ROWS, MAX_ROWS)
	if next_rows == rows_count:
		return
	rows_count = next_rows
	_rebuild_board()
	_update_row_ui()
	Sfx.sfx("click")


func _update_row_ui() -> void:
	if row_down_btn == null:
		return
	row_down_btn.text = "− %d" % rows_count
	row_up_btn.text = "%d +" % rows_count
	row_down_btn.disabled = rows_count <= MIN_ROWS or not balls.is_empty()
	row_up_btn.disabled = rows_count >= MAX_ROWS or not balls.is_empty()
	drop_btn.disabled = not ready_phys


func _rebuild_board() -> void:
	if world != null and is_instance_valid(world):
		world.free()
	world = Node2D.new()
	board.add_child(world)
	board.rows_count = rows_count
	var board_width := maxf(1.0, board.size.x)
	var board_height := maxf(1.0, board.size.y)
	var top := 8.0
	var bucket_height := 22.0
	var floor_y := board_height - bucket_height
	var dx := maxf(6.0, minf((board_width - 20.0) / float(rows_count + 1), 26.0))
	var dy := maxf(5.0, (floor_y - top - 12.0) / float(rows_count))
	var cx := board_width * 0.5
	board.cx = cx
	board.dx = dx
	board.dy = dy
	board.floor_y = floor_y
	board.pins.clear()
	board.multipliers = _make_multipliers(rows_count)
	var pin_material := PhysicsMaterial.new()
	pin_material.bounce = 0.48
	pin_material.friction = 0.08
	for row in rows_count:
		var count := row + 3
		for column in count:
			var pin_position := Vector2(
				cx + (float(column) - float(count - 1) * 0.5) * dx,
				top + 10.0 + float(row) * dy
			)
			board.pins.append(pin_position)
			_add_static_circle(pin_position, 2.2, pin_material)
	var half_width := float(rows_count + 1) * 0.5 * dx
	_add_static_wall(Vector2(cx - half_width - 5.0, floor_y * 0.5), Vector2(10.0, floor_y + 30.0))
	_add_static_wall(Vector2(cx + half_width + 5.0, floor_y * 0.5), Vector2(10.0, floor_y + 30.0))
	board.queue_redraw()


func _add_static_circle(position: Vector2, radius: float, material: PhysicsMaterial) -> void:
	var body := StaticBody2D.new()
	body.position = position
	body.physics_material_override = material
	var collision := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = radius
	collision.shape = shape
	body.add_child(collision)
	world.add_child(body)


func _add_static_wall(position: Vector2, wall_size: Vector2) -> void:
	var body := StaticBody2D.new()
	body.position = position
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = wall_size
	collision.shape = shape
	body.add_child(collision)
	world.add_child(body)


func _make_binomial_weights(count: int) -> Array[float]:
	var weights: Array[float] = []
	var current := 1.0
	var total := 0.0
	for index in range(count + 1):
		if index > 0:
			current *= float(count - index + 1) / float(index)
		weights.append(current)
		total += current
	for index in weights.size():
		weights[index] /= total
	return weights


func _sample_binomial_bin() -> int:
	var weights := _make_binomial_weights(rows_count)
	var roll := randf()
	var cumulative := 0.0
	for index in weights.size():
		cumulative += weights[index]
		if roll <= cumulative:
			return index
	return rows_count


func _make_multipliers(count: int) -> Array[float]:
	## Симметричные выплаты нормированы к RTP 90%; центральные лунки — частые и низкие.
	var weights := _make_binomial_weights(count)
	var raw_values: Array[float] = []
	var expected_return := 0.0
	for index in range(count + 1):
		var edge_distance := mini(index, count - index)
		var raw_value: float = RAW_MULTIPLIERS_BY_EDGE[mini(edge_distance, RAW_MULTIPLIERS_BY_EDGE.size() - 1)]
		raw_values.append(raw_value)
		expected_return += weights[index] * raw_value
	var scale := TARGET_RTP / maxf(0.000001, expected_return)
	var result: Array[float] = []
	for raw_value in raw_values:
		result.append(GameState.money_round(raw_value * scale * 100.0) / 100.0)
	return result


func _drop() -> void:
	if not ready_phys:
		return
	if not spend(bet):
		return
	var ball := Ball.new()
	ball.stake = bet
	ball.target_bin = _sample_binomial_bin()
	ball.position = Vector2(board.cx + randf_range(-0.5, 0.5), 3.0)
	ball.gravity_scale = 0.55
	ball.linear_damp = 0.18
	var ball_material := PhysicsMaterial.new()
	ball_material.bounce = 0.32
	ball_material.friction = 0.08
	ball.physics_material_override = ball_material
	var collision := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 4.0
	collision.shape = shape
	ball.add_child(collision)
	world.add_child(ball)
	balls.append(ball)
	_update_row_ui()
	Sfx.sfx("ball")


func _physics_process(_delta: float) -> void:
	if not ready_phys or board == null:
		return
	var index := balls.size() - 1
	while index >= 0:
		var ball: Ball = balls[index]
		ball.age += _delta
		var target_x := board.cx + (float(ball.target_bin) - float(rows_count) * 0.5) * board.dx
		var horizontal_error := target_x - ball.position.x
		var desired_velocity := clampf(horizontal_error * 2.2, -230.0, 230.0)
		ball.linear_velocity.x = desired_velocity
		if ball.age > 7.0 and ball.linear_velocity.length() < 8.0:
			ball.apply_central_impulse(Vector2(randf_range(-18.0, 18.0), -12.0))
			ball.age = 5.0
		if ball.position.y >= board.floor_y:
			balls.remove_at(index)
			_settle(ball)
		index -= 1
	if balls.is_empty():
		_update_row_ui()


func _settle(ball: Ball) -> void:
	var target_index := clampi(ball.target_bin, 0, rows_count)
	var multiplier: float = board.multipliers[target_index]
	var payout := GameState.money_round(ball.stake * multiplier)
	var effect_position := ball.global_position
	ball.queue_free()
	if payout > 0.0:
		GameState.add_balance(payout)
	Fx.float_text(
		self,
		effect_position,
		"x%s" % GameState.fmt(multiplier),
		Color(1.0, 0.9, 0.4) if multiplier >= 1.0 else Color(1.0, 0.5, 0.5),
		14
	)
	if multiplier >= 5.0:
		Sfx.sfx("jackpot")
		Fx.shake(cam, 9.0, 0.55)
		Fx.vibrate(240)
		Fx.rainbow_burst(effect_position, 18)
		banner("x%s!" % GameState.fmt(multiplier))
	elif multiplier >= 2.0:
		Sfx.sfx("bigwin")
		Fx.vibrate(110)
		Fx.burst(effect_position, Color(1.0, 0.85, 0.3), 22, 200.0)
	elif multiplier >= 1.0:
		Sfx.sfx("win")
		Fx.vibrate(30)
	else:
		Sfx.sfx("coin")
		Fx.vibrate(18)
	if balls.is_empty() and not _round_finishing:
		_finish_when_empty()


func _finish_when_empty() -> void:
	_round_finishing = true
	await wait(0.5)
	if balls.is_empty():
		end_round()
	_round_finishing = false
	_update_row_ui()

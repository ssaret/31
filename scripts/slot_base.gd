extends "res://scripts/base_game.gd"
## Общая слот-платформа: 5/6 барабанов, Scatter/Free Spins, Bonus Buy и 10 рангов сложности.

const ReelScript := preload("res://scripts/reel.gd")

var slot_id := "slot"
var cols := 5
var rows := 3
var sym_ids: Array = []
var sym_w: Array = []
var paytable: Dictionary = {}
var pay2: Dictionary = {}
var wild_id := "wild"
var scatter_id := "scatter"
var lines: Array = []
var reels: Array = []
var grid: Array = []
var spin_btn: Button
var bonus_btn: Button
var rank_label: Label
var bonus_buy_cost := 80.0
var bonus_buy_enabled := true
var _tick_gate := 0.0
var _rank_level := 1
var _rank_xp := 0
var _bonus_purchase := false


func build_field(f: Control) -> void:
	reels.clear()
	grid.clear()
	if lines.is_empty():
		lines = _default_lines()
	rank_label = UI.label("УР.1/10 · 0 XP", 10, GameState.pal()["accent"])
	rank_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	rank_label.offset_top = 0
	rank_label.offset_bottom = 20
	f.add_child(rank_label)
	var reel_row := HBoxContainer.new()
	reel_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	reel_row.offset_top = 22
	reel_row.offset_bottom = -22
	reel_row.add_theme_constant_override("separation", 3)
	f.add_child(reel_row)
	for column_index in range(cols):
		var reel: Variant = ReelScript.new()
		reel.wild_id = wild_id
		reel.setup(sym_ids, sym_w, rows)
		reel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		reel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		reel.tick.connect(_on_tick)
		reel.stopped.connect(_on_stopped)
		reel_row.add_child(reel)
		reels.append(reel)
		grid.append([])
	_load_rank()
	spin_btn = add_action("КРУТИТЬ", on_spin)
	if bonus_buy_enabled:
		bonus_btn = add_action("BONUS BUY", on_bonus_buy, Color(0.55, 0.32, 0.06))
	extra_build(f)
	_update_rank_ui()
	_refresh_bet_ui()


func _default_lines() -> Array:
	var middle := int(floor(float(rows - 1) * 0.5))
	var top := 0
	var bottom := rows - 1
	var center_line: Array = []
	var top_line: Array = []
	var bottom_line: Array = []
	var zig_a: Array = []
	var zig_b: Array = []
	for column_index in range(cols):
		center_line.append(middle)
		top_line.append(top)
		bottom_line.append(bottom)
		zig_a.append(top if column_index % 2 == 0 else bottom)
		zig_b.append(bottom if column_index % 2 == 0 else top)
	return [center_line, top_line, bottom_line, zig_a, zig_b]


func extra_build(_field: Control) -> void:
	return


func _load_rank() -> void:
	var progress: Dictionary = GameState.slot_progress(slot_id)
	_rank_level = clampi(int(progress.get("level", 1)), 1, 10)
	_rank_xp = maxi(0, int(progress.get("xp", 0)))


func award_rank_xp(amount: int) -> void:
	if slot_id.is_empty() or amount <= 0:
		return
	GameState.add_slot_xp(slot_id, amount)
	_load_rank()
	_update_rank_ui()


func _update_rank_ui() -> void:
	if rank_label == null:
		return
	var needed := GameState.slot_xp_needed(_rank_level)
	var xp_text := "MAX" if _rank_level >= 10 else "%d/%d XP" % [_rank_xp, needed]
	rank_label.text = "УР.%d/10 · %s" % [_rank_level, xp_text]


func _on_tick() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _tick_gate > 0.05:
		_tick_gate = now
		Sfx.sfx("reel")


func _on_stopped() -> void:
	Sfx.sfx("stop")
	Fx.vibrate(15)


func pick_symbol() -> String:
	var total := 0.0
	for weight in sym_w:
		total += maxf(0.0, float(weight))
	if total <= 0.0 or sym_ids.is_empty():
		return "seven"
	var roll := randf() * total
	for i in range(sym_ids.size()):
		roll -= maxf(0.0, float(sym_w[i]))
		if roll <= 0.0:
			return str(sym_ids[i])
	return str(sym_ids[0])


func gen_col() -> Array:
	var column: Array = []
	for _row in range(rows):
		column.append(pick_symbol())
	return column


func gen_grid() -> Array:
	var result: Array = []
	for _column in range(cols):
		result.append(gen_col())
	return result


func on_spin() -> void:
	if busy or not take_bet():
		return
	_set_slot_controls_disabled(true)
	pre_spin()
	await do_spin()
	award_rank_xp(1)
	_set_slot_controls_disabled(false)
	end_round()


func on_bonus_buy() -> void:
	if busy or not bonus_buy_enabled:
		return
	var cost := minf(1.0e308, bet * bonus_buy_cost)
	if not spend(cost):
		return
	busy = true
	_bonus_purchase = true
	_set_slot_controls_disabled(true)
	_refresh_bet_ui()
	pre_spin()
	await run_bonus_buy()
	_bonus_purchase = false
	award_rank_xp(5)
	_set_slot_controls_disabled(false)
	end_round()


func run_bonus_buy() -> void:
	await do_spin()


func _set_slot_controls_disabled(disabled_state: bool) -> void:
	if spin_btn != null:
		spin_btn.disabled = disabled_state
	if bonus_btn != null:
		bonus_btn.disabled = disabled_state


func pre_spin() -> void:
	return


func do_spin() -> void:
	grid = gen_grid()
	await animate(grid)
	await resolve(1.0)


func animate(result_grid: Array, which: Array = []) -> void:
	var reel_indices: Array = which
	if reel_indices.is_empty():
		reel_indices = range(cols)
	var last_reel: Variant = null
	var order := 0
	for column_index in reel_indices:
		var reel: Variant = reels[int(column_index)]
		var final_column: Array = result_grid[int(column_index)]
		reel.spin_to(final_column, randi_range(9, 14) + order * 3, 0.8 + 0.2 * float(order))
		last_reel = reel
		order += 1
	if last_reel != null:
		await last_reel.stopped


func line_win(symbols: Array) -> float:
	var base_symbol := ""
	for symbol in symbols:
		if str(symbol) != wild_id:
			base_symbol = str(symbol)
			break
	if base_symbol.is_empty():
		return float(paytable.get(wild_id, 0.0))
	var count := 0
	for symbol in symbols:
		if str(symbol) == base_symbol or str(symbol) == wild_id:
			count += 1
		else:
			break
	if count == symbols.size():
		return float(paytable.get(base_symbol, 0.0))
	if count == 2 and pay2.has(base_symbol):
		return float(pay2[base_symbol])
	return 0.0


func eval_lines() -> Dictionary:
	var total := 0.0
	var winning_cells: Array = []
	for line in lines:
		if line.size() != cols:
			continue
		var symbols: Array = []
		for column_index in range(cols):
			var row_index := int(line[column_index])
			if row_index < grid[column_index].size():
				symbols.append(grid[column_index][row_index])
		if symbols.size() != cols:
			continue
		var multiplier := line_win(symbols)
		if multiplier > 0.0:
			total += multiplier / float(maxi(1, lines.size()))
			for column_index in range(cols):
				winning_cells.append(Vector2i(column_index, int(line[column_index])))
	return {"mult": total, "cells": winning_cells}


func flash_cells(cells: Array) -> void:
	for column_index in range(cols):
		var winning_rows: Array = []
		for cell in cells:
			if int(cell.x) == column_index and not winning_rows.has(int(cell.y)):
				winning_rows.append(int(cell.y))
		if not winning_rows.is_empty():
			reels[column_index].flash(winning_rows)


func scatter_count(result_grid: Array = []) -> int:
	var source: Array = grid if result_grid.is_empty() else result_grid
	var count := 0
	for column in source:
		for symbol in column:
			if str(symbol) == scatter_id:
				count += 1
	return count


func resolve(extra_multiplier: float) -> void:
	var result: Dictionary = eval_lines()
	var multiplier: float = float(result["mult"]) * extra_multiplier
	if multiplier > 0.0:
		flash_cells(result["cells"])
		var amount := maxf(1.0, GameState.money_round(bet * multiplier))
		await wait(0.35)
		pay(amount, "x%.2f" % multiplier)
		await wait(0.45)
	else:
		lose_fx("Не повезло")


func update_grid_visual() -> void:
	for column_index in range(mini(cols, reels.size())):
		if column_index < grid.size():
			reels[column_index].show_grid(grid[column_index])


func _refresh_bet_ui() -> void:
	super._refresh_bet_ui()
	if bonus_btn != null:
		var cost := minf(1.0e308, bet * bonus_buy_cost)
		bonus_btn.text = "BONUS %s" % GameState.fmt(cost)
		bonus_btn.disabled = busy or GameState.balance < cost

extends "res://scripts/slot_base.gd"
## ANCIENT GODS: expanding sticky Wild columns and retriggerable free spins.

var free_spins_left := 0
var sticky_columns: Array[int] = []
var feature_label: Label

func _configure() -> void:
	title_text = "ANCIENT GODS"
	slot_id = "ancient_gods"
	cols = 5
	rows = 4
	wild_id = "wild"
	scatter_id = "scatter"
	sym_ids = ["ankh", "eye", "scarab", "sun", "mask", "wild", "scatter"]
	sym_w = [9, 9, 8, 8, 7, 2, 1]
	paytable = {"ankh": 2.6, "eye": 2.2, "scarab": 1.8, "sun": 1.5, "mask": 1.2, "wild": 4.0}
	bonus_buy_cost = 100.0

func extra_build(f: Control) -> void:
	feature_label = UI.label("TEMPLE WILDS · 3 SCATTER = FREE SPINS", 9, Color(0.96, 0.78, 0.32))
	feature_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	feature_label.offset_top = -18
	feature_label.offset_bottom = 0
	f.add_child(feature_label)

func _spin_round(free_mode: bool, spin_index: int) -> float:
	grid = gen_grid()
	if free_mode:
		for column_index in sticky_columns:
			for row_index in range(rows):
				grid[column_index][row_index] = wild_id
	if randf() < 0.12 + float(_rank_level) * 0.012:
		var col := randi_range(0, cols - 1)
		for row_index in range(rows):
			grid[col][row_index] = wild_id
		if free_mode and not sticky_columns.has(col):
			sticky_columns.append(col)
			reels[col].expand_wild()
	await animate(grid)
	var result := eval_lines()
	var multiplier := float(result["mult"]) * (1.0 + float(spin_index) * 0.12 if free_mode else 1.0)
	if multiplier > 0.0:
		flash_cells(result["cells"])
	if free_mode and scatter_count() >= 3 and free_spins_left < 18:
		free_spins_left = mini(18, free_spins_left + 2)
		toast("TEMPLE RETRIGGER +2", Color(1, 0.82, 0.3))
	return multiplier

func _run_free_spins(count: int) -> float:
	free_spins_left = mini(20, count)
	sticky_columns.clear()
	var total := 0.0
	var index := 0
	while free_spins_left > 0:
		free_spins_left -= 1
		index += 1
		total += await _spin_round(true, index)
		await wait(0.16)
	return total

func do_spin() -> void:
	var multiplier := await _spin_round(false, 0)
	if scatter_count() >= 3:
		var count := 8 + _rank_level
		toast("ANCIENT FREE SPINS · %d" % count, Color(1, 0.82, 0.3))
		multiplier += await _run_free_spins(count)
	if multiplier > 0.0:
		pay(maxf(1.0, GameState.money_round(bet * multiplier)), "ANCIENT GODS x%.2f" % multiplier)
	else:
		lose_fx("Боги не ответили")

func run_bonus_buy() -> void:
	var multiplier := await _run_free_spins(10 + _rank_level)
	if multiplier > 0.0:
		pay(maxf(1.0, GameState.money_round(bet * multiplier)), "TEMPLE BONUS x%.2f" % multiplier)
	else:
		lose_fx("Храм закрыт")

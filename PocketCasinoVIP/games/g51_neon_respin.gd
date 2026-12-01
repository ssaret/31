extends "res://scripts/slot_base.gd"
## NEON RESPIN: 5x3 locked Wilds and respins that reset on new feature symbols.

var respins_left := 0
var locked: Array[Vector2i] = []
var feature_label: Label

func _configure() -> void:
	title_text = "NEON RESPIN"
	slot_id = "neon_respin"
	cols = 5
	rows = 3
	wild_id = "wild"
	scatter_id = "scatter"
	sym_ids = ["neon", "star", "heart", "bolt", "bar", "wild", "scatter", "coin"]
	sym_w = [8, 8, 9, 9, 10, 2, 1, 2]
	paytable = {"neon": 2.5, "star": 2.0, "heart": 1.6, "bolt": 1.4, "bar": 1.0, "wild": 4.5}
	bonus_buy_cost = 90.0

func extra_build(f: Control) -> void:
	feature_label = UI.label("LOCKED WILDS · RESPIN FEATURE", 9, Color(0.35, 0.92, 1.0))
	feature_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	feature_label.offset_top = -18
	feature_label.offset_bottom = 0
	f.add_child(feature_label)

func _respin_round(index: int) -> float:
	grid = gen_grid()
	for point in locked:
		grid[point.x][point.y] = wild_id
	await animate(grid)
	var new_locks: Array[Vector2i] = []
	var scatter_total := scatter_count()
	for column_index in range(cols):
		for row_index in range(rows):
			var symbol := str(grid[column_index][row_index])
			if symbol == "coin" or symbol == wild_id:
				var point := Vector2i(column_index, row_index)
				if not locked.has(point):
					new_locks.append(point)
	if not new_locks.is_empty():
		locked.append_array(new_locks)
		respins_left = 3
		for point in new_locks:
			reels[point.x].flash([point.y])
	else:
		respins_left -= 1
	var result := eval_lines()
	var multiplier := float(result["mult"]) * (1.0 + float(index) * 0.2)
	if multiplier > 0.0: flash_cells(result["cells"])
	if scatter_total >= 3 and respins_left < 18:
		respins_left = mini(18, respins_left + 2)
	return multiplier

func _run_respin_feature(initial: int) -> float:
	locked.clear()
	respins_left = initial
	var total := 0.0
	var index := 0
	while respins_left > 0 and index < 30:
		index += 1
		total += await _respin_round(index)
		await wait(0.18)
	return total

func do_spin() -> void:
	grid = gen_grid()
	await animate(grid)
	var multiplier := float(eval_lines()["mult"])
	if scatter_count() >= 3:
		toast("NEON RESPIN ACTIVATED", Color(0.3, 0.92, 1.0))
		multiplier += await _run_respin_feature(3 + int(_rank_level / 2))
	if multiplier > 0.0:
		pay(maxf(1.0, GameState.money_round(bet * multiplier)), "NEON RESPIN x%.2f" % multiplier)
	else:
		lose_fx("Неон погас")

func run_bonus_buy() -> void:
	var multiplier := await _run_respin_feature(5 + _rank_level)
	if multiplier > 0.0:
		pay(maxf(1.0, GameState.money_round(bet * multiplier)), "NEON BONUS x%.2f" % multiplier)
	else:
		lose_fx("Респины закончились")

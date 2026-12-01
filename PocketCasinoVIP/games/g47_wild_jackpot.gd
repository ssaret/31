extends "res://scripts/slot_base.gd"
## WILD JACKPOT: 5x4, липкие Wild, Scatter-фриспины и отдельный прогрессивный Grand.

var jackpot_label: Label
var sticky_wilds: Array = []
var free_spins_left := 0


func _configure() -> void:
	title_text = "WILD JACKPOT"
	slot_id = "wild_jackpot"
	cols = 5
	rows = 4
	wild_id = "wild"
	scatter_id = "scatter"
	sym_ids = ["diamond", "crown", "seven", "bar", "bell", "wild", "scatter", "jackpot"]
	sym_w = [6, 7, 9, 10, 10, 2, 1, 1]
	paytable = {"diamond": 18.0, "crown": 10.0, "seven": 7.0, "bar": 4.0, "bell": 2.2, "wild": 15.0}
	bonus_buy_cost = 105.0


func extra_build(f: Control) -> void:
	jackpot_label = UI.label("GRAND %s" % GameState.fmt(GameState.vip_jackpot), 10, Color(1, 0.84, 0.3))
	jackpot_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	jackpot_label.offset_top = -18
	jackpot_label.offset_bottom = 0
	f.add_child(jackpot_label)


func pre_spin() -> void:
	GameState.vip_jackpot = minf(1.0e308, GameState.vip_jackpot + maxf(1.0, GameState.money_round(bet * 0.035)))
	if jackpot_label != null:
		jackpot_label.text = "GRAND %s" % GameState.fmt(GameState.vip_jackpot)


func _build_spin_grid(free_mode: bool) -> void:
	grid = gen_grid()
	if free_mode:
		for position in sticky_wilds:
			grid[position.x][position.y] = wild_id
	if randf() < 0.16 + float(_rank_level) * 0.015:
		var wild_column := randi_range(0, cols - 1)
		var wild_row := randi_range(0, rows - 1)
		var wild_position := Vector2i(wild_column, wild_row)
		grid[wild_column][wild_row] = wild_id
		if free_mode and not sticky_wilds.has(wild_position):
			sticky_wilds.append(wild_position)


func _spin_jackpot_round(free_mode: bool, index: int) -> float:
	_build_spin_grid(free_mode)
	await animate(grid)
	var line_result: Dictionary = eval_lines()
	var multiplier := float(line_result["mult"])
	if free_mode:
		multiplier *= 1.0 + float(index) * 0.18
	var jackpot_count := 0
	var scatter_total := 0
	for column in grid:
		for symbol in column:
			if str(symbol) == "jackpot":
				jackpot_count += 1
			elif str(symbol) == scatter_id:
				scatter_total += 1
	if jackpot_count >= 3:
		multiplier += maxf(50.0, GameState.vip_jackpot / maxf(1.0, bet))
		GameState.vip_jackpot = 25000.0
		if jackpot_label != null:
			jackpot_label.text = "GRAND %s" % GameState.fmt(GameState.vip_jackpot)
			toast("PROGRESSIVE GRAND!", Color(1, 0.85, 0.25))
	if multiplier > 0.0:
		flash_cells(line_result["cells"])
	if free_mode and scatter_total >= 3 and free_spins_left < 18:
		free_spins_left = mini(18, free_spins_left + 2)
		toast("WILD RESPIN +2", Color(0.4, 1, 0.85))
	return multiplier


func _run_free_jackpot(count: int) -> float:
	free_spins_left = count
	sticky_wilds.clear()
	var total := 0.0
	var index := 0
	while free_spins_left > 0:
		free_spins_left -= 1
		index += 1
		total += await _spin_jackpot_round(true, index)
		await wait(0.15)
	return total


func do_spin() -> void:
	var total_multiplier := await _spin_jackpot_round(false, 0)
	if scatter_count() >= 3:
		total_multiplier += await _run_free_jackpot(8 + _rank_level)
	if total_multiplier > 0.0:
		pay(maxf(1.0, GameState.money_round(bet * total_multiplier)), "WILD JACKPOT x%.2f" % total_multiplier)
	else:
		lose_fx("Ни Wild, ни Jackpot")


func run_bonus_buy() -> void:
	var total_multiplier := await _run_free_jackpot(10 + _rank_level)
	if total_multiplier > 0.0:
		pay(maxf(1.0, GameState.money_round(bet * total_multiplier)), "WILD BONUS x%.2f" % total_multiplier)
	else:
		lose_fx("Фриспины закончились")

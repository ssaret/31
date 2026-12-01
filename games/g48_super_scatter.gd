extends "res://scripts/slot_base.gd"
## SUPER SCATTER: 6x4 Megaways-style Ways, Mystery-превращения, супер-фриспины и Bonus Buy.

var free_spins_left := 0
var super_feature_label: Label
var current_feature_multiplier := 1.0


func _configure() -> void:
	title_text = "SUPER SCATTER"
	slot_id = "super_scatter"
	cols = 6
	rows = 4
	wild_id = "wild"
	scatter_id = "scatter"
	sym_ids = ["diamond", "crown", "seven", "gem_p", "gem_b", "wild", "scatter", "mystery"]
	sym_w = [7, 7, 9, 8, 8, 2, 1, 2]
	paytable = {"diamond": 2.2, "crown": 1.6, "seven": 1.1, "gem_p": 0.75, "gem_b": 0.65}
	bonus_buy_cost = 115.0


func extra_build(f: Control) -> void:
	super_feature_label = UI.label("4 SCATTER = SUPER FREE", 10, Color(0.4, 0.95, 1.0))
	super_feature_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	super_feature_label.offset_top = -18
	super_feature_label.offset_bottom = 0
	f.add_child(super_feature_label)


func _transform_mystery(free_mode: bool) -> void:
	var symbols := ["diamond", "crown", "seven", "gem_p", "gem_b"]
	var chosen := str(symbols[randi_range(0, symbols.size() - 1)])
	var mystery_count := 0
	for column_index in range(cols):
		for row_index in range(rows):
			if str(grid[column_index][row_index]) == "mystery":
				mystery_count += 1
				grid[column_index][row_index] = chosen
	if free_mode and randf() < 0.35:
		var wild_column := randi_range(0, cols - 1)
		for row_index in range(rows):
			grid[wild_column][row_index] = wild_id
			reels[wild_column].expand_wild()
	if mystery_count > 0:
		toast("MYSTERY → %s" % chosen.to_upper(), Color(0.65, 0.9, 1.0))


func _ways_multiplier() -> float:
	var total := 0.0
	for symbol_key in paytable.keys():
		var ways := 1.0
		var streak := 0
		for column in grid:
			var matches := 0
			for symbol in column:
				if str(symbol) == str(symbol_key) or str(symbol) == wild_id:
					matches += 1
			if matches <= 0:
				break
			ways *= float(matches)
			streak += 1
		if streak >= 3:
			total += float(paytable[symbol_key]) * ways / 18.0
	return total


func _count_scatter() -> int:
	var count := 0
	for column in grid:
		for symbol in column:
			if str(symbol) == scatter_id:
				count += 1
	return count


func _spin_super_round(free_mode: bool, index: int) -> float:
	grid = gen_grid()
	await animate(grid)
	_transform_mystery(free_mode)
	update_grid_visual()
	var multiplier := _ways_multiplier()
	if free_mode:
		multiplier *= current_feature_multiplier + float(index) * 0.15
	var scatters := _count_scatter()
	if multiplier > 0.0:
		for reel in reels:
			reel.flash(range(reel.active_rows))
	if free_mode and scatters >= 4 and free_spins_left < 20:
		free_spins_left = mini(20, free_spins_left + 2)
		toast("SUPER SCATTER · +2 FREE", Color(0.4, 0.95, 1.0))
	return multiplier


func _run_super_free(count: int) -> float:
	free_spins_left = mini(count, 20)
	current_feature_multiplier = 1.5 + float(_rank_level) * 0.08
	var total := 0.0
	var index := 0
	while free_spins_left > 0:
		free_spins_left -= 1
		index += 1
		total += await _spin_super_round(true, index)
		await wait(0.16)
	return total


func do_spin() -> void:
	var total_multiplier := await _spin_super_round(false, 0)
	if _count_scatter() >= 4:
		var free_count := 10 + _rank_level
		toast("SUPER SCATTER · %d FREE" % free_count, Color(0.4, 0.95, 1.0))
		total_multiplier += await _run_super_free(free_count)
	if total_multiplier > 0.0:
		pay(maxf(1.0, GameState.money_round(bet * total_multiplier)), "SUPER SCATTER x%.2f" % total_multiplier)
	else:
		lose_fx("Собери 4 Scatter")


func run_bonus_buy() -> void:
	var total_multiplier := await _run_super_free(12 + _rank_level)
	if total_multiplier > 0.0:
		pay(maxf(1.0, GameState.money_round(bet * total_multiplier)), "SUPER BONUS x%.2f" % total_multiplier)
	else:
		lose_fx("Супер-бонус без выигрыша")

extends "res://scripts/slot_base.gd"
## MEGAWAYS VIP: 5 барабанов, 2–7 рядов на барабан, способы слева направо и фриспины.

var free_spins_left := 0
var free_spin_index := 0
var last_feature_multiplier := 1.0


func _configure() -> void:
	title_text = "MEGAWAYS VIP"
	slot_id = "megaways_vip"
	cols = 5
	rows = 7
	wild_id = "wild"
	scatter_id = "scatter"
	sym_ids = ["seven", "crown", "diamond", "bar", "bell", "wild", "scatter"]
	sym_w = [9, 8, 7, 10, 11, 2, 1]
	paytable = {"seven": 1.2, "crown": 0.85, "diamond": 0.65, "bar": 0.4, "bell": 0.25}
	bonus_buy_cost = 85.0


func _max_rows_for_rank() -> int:
	return clampi(3 + int(floor(float(_rank_level + 1) / 2.0)), 3, 7)


func _new_megaways_grid() -> void:
	grid.clear()
	var max_active := _max_rows_for_rank()
	for column_index in range(cols):
		var row_count := randi_range(2, max_active)
		var column: Array = []
		for _row in range(row_count):
			column.append(pick_symbol())
		grid.append(column)


func _ways_win() -> Dictionary:
	var total := 0.0
	var wild_count := 0
	for column in grid:
		for symbol in column:
			if str(symbol) == wild_id:
				wild_count += 1
	for symbol_key in paytable.keys():
		var streak := 0
		var ways := 1.0
		for column in grid:
			var matches := 0
			for symbol in column:
				if str(symbol) == str(symbol_key) or str(symbol) == wild_id:
					matches += 1
			if matches == 0:
				break
			streak += 1
			ways *= float(matches)
		if streak >= 3:
			var normalization := pow(float(maxi(2, _max_rows_for_rank())), float(streak - 2))
			total += float(paytable[symbol_key]) * ways / maxf(1.0, normalization)
	var wild_boost := 1.0 + minf(0.75, float(wild_count) * 0.08)
	return {"mult": total * wild_boost, "wilds": wild_count}


func _spin_megaways(free_mode: bool) -> float:
	_new_megaways_grid()
	await animate(grid)
	var result: Dictionary = _ways_win()
	var multiplier := float(result["mult"])
	var free_boost := 1.0 + float(free_spin_index) * 0.12 if free_mode else 1.0
	multiplier *= free_boost
	var scatters := scatter_count()
	if multiplier > 0.0:
		for reel in reels:
			reel.flash(range(reel.active_rows))
			await wait(0.2)
	if free_mode and scatters >= 3 and free_spins_left < 20:
		var retrigger := 2 + int(_rank_level / 4)
		free_spins_left += retrigger
		toast("SCATTER: +%d фриспина" % retrigger, Color(1, 0.85, 0.3))
	return multiplier


func _run_free_spins(count: int) -> float:
	free_spins_left = count
	free_spin_index = 0
	var accumulated := 0.0
	while free_spins_left > 0:
		free_spins_left -= 1
		free_spin_index += 1
		last_feature_multiplier = 1.0 + float(free_spin_index) * 0.12
		toast("MEGAWAYS FREE · %d" % free_spins_left, Color(0.45, 1, 0.8))
		accumulated += await _spin_megaways(true)
		await wait(0.18)
	return accumulated


func do_spin() -> void:
	var total_multiplier := await _spin_megaways(false)
	if scatter_count() >= 3:
		var count := 8 + int(_rank_level / 2)
		toast("MEGA BONUS · %d ФРИСПИНОВ" % count, Color(1, 0.85, 0.25))
		Sfx.sfx("jackpot")
		Fx.vibrate(180)
		total_multiplier += await _run_free_spins(count)
	if total_multiplier > 0.0:
		pay(maxf(1.0, GameState.money_round(bet * total_multiplier)), "MEGA x%.2f" % total_multiplier)
	else:
		lose_fx("Нет выигрышных способов")


func run_bonus_buy() -> void:
	var count := 10 + _rank_level
	toast("BONUS BUY · %d ФРИСПИНОВ" % count, Color(1, 0.85, 0.25))
	var total_multiplier := await _run_free_spins(count)
	if total_multiplier > 0.0:
		pay(maxf(1.0, GameState.money_round(bet * total_multiplier)), "MEGA BONUS x%.2f" % total_multiplier)
	else:
		lose_fx("Бонус без комбинаций")

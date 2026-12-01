extends "res://scripts/slot_base.gd"
## MEGA MONEY: 6x4 all-ways reel slot, coin collection and free-spin feature.

var free_spins_left := 0
var collected_coins := 0
var coin_label: Label

func _configure() -> void:
	title_text = "MEGA MONEY"
	slot_id = "mega_money"
	cols = 6
	rows = 4
	wild_id = "wild"
	scatter_id = "scatter"
	sym_ids = ["gold", "diamond", "crown", "seven", "bar", "wild", "scatter", "coin"]
	sym_w = [6, 7, 8, 10, 11, 2, 1, 3]
	paytable = {"gold": 2.8, "diamond": 2.3, "crown": 1.8, "seven": 1.4, "bar": 1.0}
	bonus_buy_cost = 110.0

func extra_build(f: Control) -> void:
	coin_label = UI.label("COINS 0", 10, Color(1, 0.83, 0.28))
	coin_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	coin_label.offset_top = -18
	coin_label.offset_bottom = 0
	f.add_child(coin_label)

func _ways_result() -> float:
	var total := 0.0
	for symbol_key in paytable.keys():
		var ways := 1.0
		var streak := 0
		for column in grid:
			var matches := 0
			for symbol in column:
				if str(symbol) == str(symbol_key) or str(symbol) == wild_id:
					matches += 1
			if matches == 0:
				break
			ways *= float(matches)
			streak += 1
		if streak >= 3:
			total += float(paytable[symbol_key]) * ways / 24.0
	return total

func _spin_round(free_mode: bool, index: int) -> float:
	grid = gen_grid()
	await animate(grid)
	var coins := 0
	for column in grid:
		for symbol in column:
			if str(symbol) == "coin": coins += 1
	collected_coins += coins
	if coin_label != null:
		coin_label.text = "COINS %d" % collected_coins
	var multiplier := _ways_result()
	if free_mode:
		multiplier *= 1.0 + float(index) * 0.1
		multiplier += float(coins) * 0.35
	if multiplier > 0.0:
		for reel in reels: reel.flash(range(reel.active_rows))
	if free_mode and scatter_count() >= 3 and free_spins_left < 18:
		free_spins_left = mini(18, free_spins_left + 2)
	return multiplier

func _run_free_spins(count: int) -> float:
	free_spins_left = mini(20, count)
	collected_coins = 0
	var total := 0.0
	var index := 0
	while free_spins_left > 0:
		free_spins_left -= 1
		index += 1
		total += await _spin_round(true, index)
		await wait(0.16)
	return total + float(collected_coins) * 0.25

func do_spin() -> void:
	collected_coins = 0
	var multiplier := await _spin_round(false, 0)
	if scatter_count() >= 3:
		var count := 8 + _rank_level
		toast("MEGA FREE SPINS · %d" % count, Color(1, 0.85, 0.28))
		multiplier += await _run_free_spins(count)
	if multiplier > 0.0:
		pay(maxf(1.0, GameState.money_round(bet * multiplier)), "MEGA MONEY x%.2f" % multiplier)
	else:
		lose_fx("Монеты не собраны")

func run_bonus_buy() -> void:
	var multiplier := await _run_free_spins(10 + _rank_level)
	if multiplier > 0.0:
		pay(maxf(1.0, GameState.money_round(bet * multiplier)), "MEGA BONUS x%.2f" % multiplier)
	else:
		lose_fx("Бонус без монет")

extends "res://scripts/slot_base.gd"
## HOLD & WIN: 5x3, фиксированные денежные монеты, 3 респина и четыре джекпот-уровня.

var jackpot_label: Label
var last_coin_count := 0


func _configure() -> void:
	title_text = "HOLD & WIN"
	slot_id = "hold_and_win"
	cols = 5
	rows = 3
	wild_id = "wild"
	scatter_id = "scatter"
	sym_ids = ["coin", "crown", "diamond", "bar", "bell", "wild", "scatter"]
	sym_w = [4, 5, 6, 8, 9, 2, 1]
	paytable = {"crown": 7.0, "diamond": 5.0, "bar": 2.4, "bell": 1.4, "wild": 8.0}
	bonus_buy_cost = 100.0


func extra_build(f: Control) -> void:
	jackpot_label = UI.label("MINI x10 · MINOR x25 · MAJOR x80 · GRAND", 9, Color(1, 0.84, 0.3))
	jackpot_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	jackpot_label.offset_top = -18
	jackpot_label.offset_bottom = 0
	f.add_child(jackpot_label)
	_upd_jackpot_label()


func _upd_jackpot_label() -> void:
	if jackpot_label != null:
		jackpot_label.text = "GRAND %s · MINI x10 / MINOR x25 / MAJOR x80" % GameState.fmt(GameState.vip_jackpot)


func pre_spin() -> void:
	GameState.vip_jackpot = minf(1.0e308, GameState.vip_jackpot + maxf(1.0, GameState.money_round(bet * 0.02)))
	_upd_jackpot_label()


func _count_coins(source: Array) -> Array:
	var positions: Array = []
	for column_index in range(cols):
		for row_index in range(rows):
			if str(source[column_index][row_index]) == "coin":
				positions.append(Vector2i(column_index, row_index))
	return positions


func _coin_value() -> float:
	return float([1, 2, 3, 5, 8, 10][randi_range(0, 5)])


func _run_hold_bonus(seed_positions: Array) -> float:
	var locked := {}
	var values := {}
	for position in seed_positions:
		locked[position] = true
		values[position] = _coin_value()
	var respins := 3
	var previous_count := locked.size()
	while respins > 0:
		var next_grid: Array = []
		for column_index in range(cols):
			var column: Array = []
			for row_index in range(rows):
				var point := Vector2i(column_index, row_index)
				if locked.has(point):
					column.append("coin")
				else:
					var coin_chance := 0.11 + float(_rank_level) * 0.012
					column.append("coin" if randf() < coin_chance else pick_symbol())
			next_grid.append(column)
		grid = next_grid
		await animate(grid)
		for position in _count_coins(grid):
			if not locked.has(position):
				locked[position] = true
				values[position] = _coin_value()
		var current_count := locked.size()
		if current_count > previous_count:
			respins = 3
			toast("НОВАЯ МОНЕТА · РЕСПИНЫ СБРОШЕНЫ", Color(1, 0.85, 0.3))
			Sfx.sfx("coin")
			Fx.vibrate(45)
		else:
			respins -= 1
		toast("HOLD & WIN · %d МОНЕТ · %d РЕСПИНА" % [current_count, respins], Color(1, 0.85, 0.3))
		previous_count = current_count
		await wait(0.25)
	var total_values := 0.0
	for value in values.values():
		total_values += float(value)
	var coin_count := locked.size()
	var jackpot_multiplier := 0.0
	if coin_count >= 15:
		jackpot_multiplier = 0.0
		var grand := maxf(GameState.vip_jackpot, bet * 250.0)
		GameState.vip_jackpot = 25000.0
		_upd_jackpot_label()
		return maxf(total_values, grand / maxf(1.0, bet))
	elif coin_count >= 12:
		jackpot_multiplier = 80.0
	elif coin_count >= 10:
		jackpot_multiplier = 25.0
	elif coin_count >= 8:
		jackpot_multiplier = 10.0
	return maxf(total_values, jackpot_multiplier)


func do_spin() -> void:
	grid = gen_grid()
	await animate(grid)
	var total_multiplier := 0.0
	var line_result: Dictionary = eval_lines()
	total_multiplier += float(line_result["mult"])
	var coins := _count_coins(grid)
	last_coin_count = coins.size()
	if coins.size() >= 6:
		toast("HOLD & WIN АКТИВИРОВАН!", Color(1, 0.85, 0.25))
		Sfx.sfx("jackpot")
		total_multiplier += await _run_hold_bonus(coins)
	else:
		var scatters := scatter_count()
		if scatters >= 3:
			var all_positions: Array = []
			for column_index in range(cols):
				for row_index in range(rows):
					all_positions.append(Vector2i(column_index, row_index))
			all_positions.shuffle()
			var bonus_seed: Array = all_positions.slice(0, 6)
			toast("SCATTER BUY-IN · HOLD & WIN", Color(1, 0.85, 0.25))
			total_multiplier += await _run_hold_bonus(bonus_seed)
	if total_multiplier > 0.0:
		pay(maxf(1.0, GameState.money_round(bet * total_multiplier)), "HOLD x%.2f" % total_multiplier)
	else:
		lose_fx("Монеты не собрались")
	_upd_jackpot_label()


func run_bonus_buy() -> void:
	var seed_positions: Array = []
	for index in range(6):
		seed_positions.append(Vector2i(index % cols, int(index / cols)))
	toast("BONUS BUY · 6 LOCKED COINS", Color(1, 0.85, 0.25))
	var bonus_multiplier := await _run_hold_bonus(seed_positions)
	if bonus_multiplier > 0.0:
		pay(maxf(1.0, GameState.money_round(bet * bonus_multiplier)), "HOLD & WIN x%.2f" % bonus_multiplier)
	else:
		lose_fx("Джекпот не собран")

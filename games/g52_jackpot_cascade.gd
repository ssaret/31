extends "res://games/g02_cascade6.gd"
## JACKPOT CASCADE: six-reel tumble slot with a shared progressive bonus symbol.

var jackpot_label: Label

func _configure() -> void:
	super._configure()
	title_text = "JACKPOT CASCADE"
	slot_id = "jackpot_cascade"
	bonus_buy_cost = 120.0
	sym_ids.append("jackpot")
	sym_w.append(0.45)

func extra_build(f: Control) -> void:
	jackpot_label = UI.label("PROGRESSIVE %s" % GameState.fmt(GameState.vip_jackpot), 9, Color(1.0, 0.82, 0.25))
	jackpot_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	jackpot_label.offset_top = -18
	jackpot_label.offset_bottom = 0
	f.add_child(jackpot_label)

func pre_spin() -> void:
	GameState.vip_jackpot = minf(1.0e308, GameState.vip_jackpot + maxf(1.0, bet * 0.025))
	if jackpot_label != null:
		jackpot_label.text = "PROGRESSIVE %s" % GameState.fmt(GameState.vip_jackpot)

func _jackpot_symbols() -> int:
	var count := 0
	for column in grid:
		for symbol in column:
			if str(symbol) == "jackpot": count += 1
	return count

func _jackpot_award(count: int) -> float:
	if count < 3:
		return 0.0
	var prize := GameState.vip_jackpot
	GameState.vip_jackpot = 25000.0
	if jackpot_label != null:
		jackpot_label.text = "PROGRESSIVE %s" % GameState.fmt(GameState.vip_jackpot)
	toast("JACKPOT HIT · %s" % GameState.fmt(prize), Color(1, 0.84, 0.2))
	return prize / maxf(1.0, bet)

func do_spin() -> void:
	grid = gen_grid()
	await animate(grid)
	var scatters := scatter_count()
	var jackpots := _jackpot_symbols()
	var total_multiplier := await _resolve_from_current_grid(false)
	total_multiplier += _jackpot_award(jackpots)
	if scatters >= 3:
		var count := 6 + _rank_level
		free_spins_left = count
		toast("JACKPOT FREE SPINS · %d" % count, Color(1, 0.84, 0.25))
		var spin_index := 0
		while free_spins_left > 0:
			free_spins_left -= 1
			spin_index += 1
			total_multiplier += await _run_cascade_round(true)
			total_multiplier += _jackpot_award(_jackpot_symbols())
			if scatter_count() >= 3 and free_spins_left < 18:
				free_spins_left = mini(18, free_spins_left + 2)
			await wait(0.14)
	if total_multiplier > 0.0:
		pay(maxf(1.0, GameState.money_round(bet * total_multiplier)), "JACKPOT CASCADE x%.2f" % total_multiplier)
	else:
		lose_fx("Нет каскада")

func run_bonus_buy() -> void:
	var total_multiplier := 0.0
	free_spins_left = 8 + _rank_level
	while free_spins_left > 0:
		free_spins_left -= 1
		total_multiplier += await _run_cascade_round(true)
		total_multiplier += _jackpot_award(_jackpot_symbols())
		await wait(0.14)
	if total_multiplier > 0.0:
		pay(maxf(1.0, GameState.money_round(bet * total_multiplier)), "JACKPOT BONUS x%.2f" % total_multiplier)
	else:
		lose_fx("Бонус закончился")

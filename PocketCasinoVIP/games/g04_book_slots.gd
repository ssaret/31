extends "res://scripts/slot_base.gd"
## BOOK OF VIP: 5x3, 3+ книги запускают фриспины, выбранный символ расширяется в Wild.

var free_spins_left := 0
var expanding_symbol := "crown"
var book_label: Label


func _configure() -> void:
	title_text = "BOOK OF VIP"
	slot_id = "book_of_vip"
	cols = 5
	rows = 3
	wild_id = "wild"
	scatter_id = "book"
	sym_ids = ["crown", "scarab", "diamond", "seven", "bar", "wild", "book"]
	sym_w = [6, 8, 7, 9, 10, 2, 1]
	paytable = {"crown": 12.0, "scarab": 7.0, "diamond": 5.0, "seven": 3.0, "bar": 1.7, "wild": 10.0}
	bonus_buy_cost = 90.0


func extra_build(f: Control) -> void:
	book_label = UI.label("КНИГА · 3+ ДЛЯ ФРИСПИНОВ", 10, Color(1, 0.82, 0.3))
	book_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	book_label.offset_top = -18
	book_label.offset_bottom = 0
	f.add_child(book_label)


func _expand_symbol() -> void:
	for column_index in range(cols):
		if grid[column_index].has(expanding_symbol):
			var expanded: Array = []
			for _row in range(rows):
				expanded.append(wild_id)
			grid[column_index] = expanded
			reels[column_index].show_grid(expanded)
			reels[column_index].expand_wild()
			Sfx.sfx("whoosh")
	await wait(0.35)


func _spin_book_round(free_mode: bool, spin_index: int = 0) -> float:
	grid = gen_grid()
	await animate(grid)
	if free_mode:
		await _expand_symbol()
	var result: Dictionary = eval_lines()
	var mult := float(result["mult"])
	if free_mode:
		mult *= 1.0 + float(spin_index) * 0.2
	if mult > 0.0:
		flash_cells(result["cells"])
	return mult


func _run_free_spins(count: int) -> float:
	free_spins_left = count
	free_spins_left = mini(free_spins_left, 18)
	expanding_symbol = ["crown", "scarab", "diamond", "seven", "bar"][randi_range(0, 4)]
	if book_label != null:
		book_label.text = "РАСШИРЕНИЕ: %s" % expanding_symbol.to_upper()
	toast("BOOK BONUS · %s · %d ФРИСПИНОВ" % [expanding_symbol.to_upper(), free_spins_left], Color(1, 0.85, 0.25))
	Sfx.sfx("jackpot")
	var total_multiplier := 0.0
	var spin_index := 0
	while free_spins_left > 0:
		free_spins_left -= 1
		spin_index += 1
		total_multiplier += await _spin_book_round(true, spin_index)
		if scatter_count() >= 3 and free_spins_left < 18:
			free_spins_left = mini(18, free_spins_left + 2)
			toast("КНИГА ПЕРЕЗАПУСКАЕТ +2", Color(1, 0.85, 0.25))
		await wait(0.18)
	return total_multiplier


func do_spin() -> void:
	var total_multiplier := await _spin_book_round(false)
	if scatter_count() >= 3:
		total_multiplier += await _run_free_spins(8 + _rank_level)
	if total_multiplier > 0.0:
		pay(maxf(1.0, GameState.money_round(bet * total_multiplier)), "BOOK x%.2f" % total_multiplier)
	else:
		lose_fx("Книга молчит")


func run_bonus_buy() -> void:
	var total_multiplier := await _run_free_spins(10 + _rank_level)
	if total_multiplier > 0.0:
		pay(maxf(1.0, GameState.money_round(bet * total_multiplier)), "FREE BOOK x%.2f" % total_multiplier)
	else:
		lose_fx("Бонус без линий")

extends "res://scripts/base_game.gd"
## Реализации 24 отдельных карточных, настольных и аркадных игр для круглого экрана.

const MAX_PAYOUT := 1.0e308

var mode_key := "aviator"
var info_label: Label
var result_label: Label
var detail_label: Label
var selector: OptionButton
var secondary_selector: OptionButton
var slider: HSlider
var scratch_grid: GridContainer
var scratch_cells: Array[Button] = []
var scratch_symbols: Array[String] = []
var scratch_open: Array[bool] = []
var scratch_count := 0
var scratch_active := false
var mega_cells: Array[Label] = []

var aviator_multiplier := 1.0
var aviator_crash := 1.0
var aviator_active: Array[bool] = [false, false]
var aviator_stakes: Array[float] = [0.0, 0.0]

var bj_deck: Array[int] = []
var bj_dealer: Array[int] = []
var bj_hands: Array = []
var bj_stakes: Array[float] = []
var bj_hand_index := 0
var bj_insurance := 0.0
var bj_split_used := false

var holdem_deck: Array[Vector2i] = []
var holdem_player: Array[Vector2i] = []
var holdem_dealer: Array[Vector2i] = []
var holdem_board: Array[Vector2i] = []
var holdem_phase := 0
var holdem_call_paid := false

var active_run := false
var run_floor := 0
var run_multiplier := 1.0
var run_bank := 0.0
var run_safe := 0
var run_mines: Array[int] = []
var run_columns := 0
var run_rows := 0
var run_shots := 0
var run_pot := 0.0
var run_turn := 0
var run_health := [100, 100]
var pending_payout := 0.0
var war_pot := 0.0
var war_depth := 0
var balloon_held := false
var balloon_size := 0.0


func _configure() -> void:
	var names := {
		"aviator": "АВИАТОР", "sicbo": "СИК БО", "scratch": "VIP СКРЕТЧ", "penalty": "СЕРИЯ ПЕНАЛЬТИ",
		"blackjack_pro": "БЛЭКДЖЕК PRO", "holdem": "КАЗИНО ХОЛДЕМ", "war": "CASINO WAR", "reddog": "RED DOG",
		"wheel_fortune": "CRAZY WHEEL", "stairs": "ЛЕСТНИЦА В НЕБО", "coin_stairs": "COIN STREAK", "lottery": "ЛОТО 6 ИЗ 36",
		"pachinko": "ЯПОНСКИЙ ПАЧИНКО", "aviator_dice": "DICE SLIDER", "diamonds": "DIAMONDS POKER", "rps": "RPS VIP",
		"roulette": "РУССКАЯ РУЛЕТКА", "goal": "GOAL MINES", "balloon": "BALLOON", "fishing": "FISH HUNTER",
		"andar_bahar": "АНДАР БАХАР", "dragon_tiger": "ДРАКОН И ТИГР", "cockfight": "ПОДПОЛЬНЫЕ БОИ", "mega_ball": "МЕГА БОЛЛ"
	}
	title_text = str(names.get(mode_key, "VIP GAME"))


func build_field(container: Control) -> void:
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 7
	root.offset_right = -7
	root.offset_top = 4
	root.offset_bottom = -4
	root.add_theme_constant_override("separation", 4)
	container.add_child(root)

	info_label = UI.label(_description(), 9, Color(0.78, 0.84, 0.95))
	info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_label.custom_minimum_size = Vector2(0, 23)
	root.add_child(info_label)

	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.015, 0.025, 0.055, 0.88)
	panel_style.border_color = GameState.pal()["accent"]
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(12)
	panel_style.content_margin_left = 5
	panel_style.content_margin_right = 5
	panel_style.content_margin_top = 5
	panel_style.content_margin_bottom = 5
	panel.add_theme_stylebox_override("panel", panel_style)
	root.add_child(panel)

	var display := VBoxContainer.new()
	display.alignment = BoxContainer.ALIGNMENT_CENTER
	display.add_theme_constant_override("separation", 4)
	panel.add_child(display)
	result_label = UI.label(_initial_result(), 22, Color(1.0, 0.84, 0.38))
	result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	display.add_child(result_label)
	detail_label = UI.label("Ставка: %s" % GameState.fmt(bet), 10, Color(0.76, 0.84, 0.95))
	detail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	display.add_child(detail_label)

	if mode_key == "mega_ball":
		_build_mega_card(display)
	if mode_key == "scratch":
		_build_scratch(display)
	_build_selectors(root)
	_build_special_controls(root)
	_setup_actions()


func _description() -> String:
	var descriptions := {
		"aviator": "ДВЕ НЕЗАВИСИМЫЕ СТАВКИ · ДВА ОТДЕЛЬНЫХ CASH OUT",
		"sicbo": "ТРИ КОСТИ · СУММА, ДУБЛЬ, ТРИПЛ И БОЛЬШЕ / МЕНЬШЕ",
		"scratch": "СОТРИ 9 ПОЛЕЙ ПАЛЬЦЕМ · НАЙДИ ТРИ ОДИНАКОВЫХ",
		"penalty": "ВЫБЕРИ УГОЛ · СЕРИЯ ГОЛОВ УВЕЛИЧИВАЕТ МНОЖИТЕЛЬ",
		"blackjack_pro": "21 ОЧКО · HIT / STAND / DOUBLE / SPLIT / INSURANCE",
		"holdem": "2 КАРТЫ · FLOP / TURN / RIVER · CALL ИЛИ FOLD",
		"war": "ДУЭЛЬ СТАРШИХ КАРТ · ПРИ НИЧЬЕЙ НАЧИНАЕТСЯ WAR",
		"reddog": "ТРЕТЬЯ КАРТА ДОЛЖНА ПОПАСТЬ МЕЖДУ ДВУМЯ",
		"wheel_fortune": "16 СЕКТОРОВ · БОНУСНЫЕ СЕКТОРА · РИСК УДВОЕНИЯ",
		"stairs": "10 ЭТАЖЕЙ · ВЫБИРАЙ БЕЗОПАСНУЮ ДВЕРЬ ИЛИ ЗАБИРАЙ",
		"coin_stairs": "ОРЁЛ ИЛИ РЕШКА · КАЖДЫЙ УСПЕХ УДВАИВАЕТ БАНК",
		"lottery": "ТИРАЖ 6 ИЗ 36 · БЫСТРЫЙ БИЛЕТ X2",
		"pachinko": "ПЯТЬ ШАРОВ · БАМПЕРЫ · СРЕДНИЙ МНОЖИТЕЛЬ ЛУНКИ",
		"aviator_dice": "ШАНС 2–98% · МНОЖИТЕЛЬ ПЕРЕСЧИТЫВАЕТСЯ САМ",
		"diamonds": "ПЯТЬ КРИСТАЛЛОВ · ПАРА, СЕТ, ФУЛЛ-ХАУС, ФЛЕШ И КАРЕ",
		"rps": "КАМЕНЬ / НОЖНИЦЫ / БУМАГА · СЕРИЯ ПРОТИВ БОССА КЛУБА",
		"roulette": "6 КАМОР · 1–5 ПАТРОНОВ · ЗАБИРАЙ ПОСЛЕ ХОЛОСТОГО СПУСКА",
		"goal": "МИННОЕ ПОЛЕ 3×4 / 4×7 / 5×10 · ПРОЙДИ ДО ВОРОТ",
		"balloon": "УДЕРЖИВАЙ КНОПКУ · ОТПУСТИ ШАР ДО ВЗРЫВА",
		"fishing": "ПЯТЬ ВЫСТРЕЛОВ · СЕРЕБРЯНАЯ, ЗОЛОТАЯ РЫБА И АКУЛА-БОСС",
		"andar_bahar": "УГАДАЙ СТОРОНУ, ГДЕ ПОЯВИТСЯ РАНГ КАРТЫ-ДЖОКЕРА",
		"dragon_tiger": "ОДНА КАРТА ПРОТИВ ОДНОЙ · НИЧЬЯ ПЛАТИТ 8X",
		"cockfight": "АРЕНА БОЙЦОВ · ЗДОРОВЬЕ, КРИТИЧЕСКИЕ УДАРЫ И КОЭФФИЦИЕНТЫ",
		"mega_ball": "КАРТОЧКА 5×5 · 25 ШАРОВ · ФИНАЛЬНЫЙ БОНУС ДО 100X"
	}
	return str(descriptions.get(mode_key, "VIP GAME"))


func _initial_result() -> String:
	var values := {
		"aviator": "✈ 1.00x", "sicbo": "⚄  ⚂  ⚅", "scratch": "◆  ◆  ◆", "penalty": "🥅",
		"blackjack_pro": "♠ 21", "holdem": "♠ ♥ ♦ ♣", "war": "⚔", "reddog": "7 · ? · 9",
		"wheel_fortune": "◉", "stairs": "10 ЭТАЖЕЙ", "coin_stairs": "🪙 x1", "lottery": "6 / 36",
		"pachinko": "● ● ● ● ●", "aviator_dice": "50% · 1.94x", "diamonds": "💎 💎 💎",
		"rps": "✊ ✌ ✋", "roulette": "🔫", "goal": "▦", "balloon": "🎈", "fishing": "🐟",
		"andar_bahar": "A  |  B", "dragon_tiger": "🐉  VS  🐅", "cockfight": "100 : 100", "mega_ball": "B I N G O"
	}
	return str(values.get(mode_key, "ГОТОВ К ИГРЕ"))


func _options_for_mode() -> Array:
	match mode_key:
		"aviator": return ["B · 0.5x", "B · 1x", "B · 2x"]
		"sicbo": return ["Сумма 4", "Сумма 5", "Сумма 6", "Сумма 7", "Сумма 8", "Сумма 9", "Сумма 10", "Сумма 11", "Сумма 12", "Сумма 13", "Сумма 14", "Сумма 15", "Сумма 16", "Сумма 17", "Дубль", "Трипл", "Больше 10", "Меньше 11"]
		"penalty": return ["Левый низ", "Левый верх", "Центр", "Правый верх", "Правый низ"]
		"stairs": return ["Левая дверь", "Средняя дверь", "Правая дверь"]
		"lottery": return ["Один билет", "Быстрый билет x2"]
		"roulette": return ["1 патрон", "2 патрона", "3 патрона", "4 патрона", "5 патронов"]
		"goal": return ["3 × 4 · легко", "4 × 7 · средне", "5 × 10 · сложно"]
		"fishing": return ["Серебряная рыба", "Золотая рыба", "Акула-босс", "Любая цель"]
		"andar_bahar": return ["АНДАР", "БАХАР"]
		"dragon_tiger": return ["ДРАКОН", "ТИГР", "НИЧЬЯ 8X"]
		"cockfight": return ["Красный · x1.8", "Золотой · x2.4"]
		"rps": return ["✊ Камень", "✌ Ножницы", "✋ Бумага"]
		"reddog": return ["СТАВКА НА ДИАПАЗОН"]
		_: return []


func _build_selectors(root: VBoxContainer) -> void:
	var options := _options_for_mode()
	if not options.is_empty():
		selector = OptionButton.new()
		selector.custom_minimum_size = Vector2(0, 27)
		selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		selector.add_theme_font_size_override("font_size", 10)
		for option in options:
			selector.add_item(str(option))
		root.add_child(selector)
	if mode_key == "goal":
		secondary_selector = OptionButton.new()
		secondary_selector.custom_minimum_size = Vector2(0, 26)
		secondary_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		secondary_selector.add_theme_font_size_override("font_size", 10)
		for index in range(3):
			secondary_selector.add_item("Клетка %d" % (index + 1))
		root.add_child(secondary_selector)


func _build_scratch(container: VBoxContainer) -> void:
	scratch_grid = GridContainer.new()
	scratch_grid.columns = 3
	scratch_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	scratch_grid.add_theme_constant_override("h_separation", 4)
	scratch_grid.add_theme_constant_override("v_separation", 4)
	container.add_child(scratch_grid)
	for index in range(9):
		var cell := UI.button("✦", Color(0.25, 0.19, 0.4), 15)
		cell.custom_minimum_size = Vector2(54, 29)
		cell.pressed.connect(_scratch_reveal.bind(index))
		scratch_grid.add_child(cell)
		scratch_cells.append(cell)


func _build_mega_card(container: VBoxContainer) -> void:
	var card := GridContainer.new()
	card.columns = 5
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.add_theme_constant_override("h_separation", 3)
	card.add_theme_constant_override("v_separation", 2)
	container.add_child(card)
	for index in range(25):
		var cell := UI.label("··", 8, Color(0.86, 0.91, 1.0))
		cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.custom_minimum_size = Vector2(31, 16)
		card.add_child(cell)
		mega_cells.append(cell)


func _build_special_controls(root: VBoxContainer) -> void:
	if mode_key == "aviator_dice":
		slider = HSlider.new()
		slider.min_value = 2
		slider.max_value = 98
		slider.step = 1
		slider.value = 50
		slider.value_changed.connect(_dice_chance_changed)
		root.add_child(slider)
	if mode_key == "balloon":
		var hint := UI.label("УДЕРЖИВАЙ КНОПКУ · ОТПУСТИ ДЛЯ ВЫПЛАТЫ", 8, Color(1, 0.76, 0.36))
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		root.add_child(hint)


func _setup_actions() -> void:
	clear_actions()
	if mode_key == "balloon":
		var hold_button := UI.button("УДЕРЖИВАТЬ", Color(0.12, 0.48, 0.24), 12)
		hold_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hold_button.button_down.connect(_balloon_start)
		hold_button.button_up.connect(_balloon_release)
		action_row.add_child(hold_button)
	else:
		add_action("ИГРАТЬ", _play, Color(0.12, 0.48, 0.24))


func _play() -> void:
	if busy:
		return
	match mode_key:
		"aviator": await _play_aviator()
		"sicbo": await _play_sicbo()
		"scratch": _play_scratch()
		"penalty": await _play_penalty()
		"blackjack_pro": await _bj_deal()
		"holdem": _holdem_start()
		"war": await _play_war()
		"reddog": await _play_reddog()
		"wheel_fortune": await _play_wheel()
		"stairs": _start_stairs()
		"coin_stairs": _start_coin_streak()
		"lottery": await _play_lottery()
		"pachinko": await _play_pachinko()
		"aviator_dice": await _play_dice_slider()
		"diamonds": await _play_diamonds()
		"rps": await _play_rps()
		"roulette": _start_roulette()
		"goal": _start_goal()
		"fishing": _start_fishing()
		"andar_bahar": await _play_andar_bahar()
		"dragon_tiger": await _play_dragon_tiger()
		"cockfight": await _play_cockfight()
		"mega_ball": await _play_mega_ball()


func _set_result(main_text: String, detail: String = "") -> void:
	if result_label != null:
		result_label.text = main_text
	if detail_label != null and not detail.is_empty():
		detail_label.text = detail


func _finish_win(amount: float, label: String) -> void:
	pay(clampf(amount, 0.0, MAX_PAYOUT), label)
	await wait(0.55)
	end_round()
	_setup_actions()


func _finish_loss(label: String) -> void:
	lose_fx(label)
	await wait(0.55)
	end_round()
	_setup_actions()


func _history_add(key: String, value: String, limit: int = 8) -> void:
	var history: Array = GameState.flags.get(key, [])
	history.push_front(value)
	while history.size() > limit:
		history.pop_back()
	GameState.flags[key] = history
	GameState.save_game()


func _selected() -> String:
	if selector == null or selector.item_count == 0:
		return ""
	return selector.get_item_text(selector.selected)


# ── AVIATOR ────────────────────────────────────────────────────────────────
func _play_aviator() -> void:
	var factors := [0.5, 1.0, 2.0]
	var stake_a := bet
	var stake_b := bet * float(factors[clampi(selector.selected if selector != null else 1, 0, 2)])
	if not spend(stake_a):
		return
	if not spend(stake_b):
		GameState.add_balance(stake_a)
		return
	busy = true
	_refresh_bet_ui()
	aviator_stakes = [stake_a, stake_b]
	aviator_active = [true, true]
	aviator_multiplier = 1.0
	aviator_crash = clampf(0.98 / maxf(0.0001, randf()), 1.0, 10000.0)
	clear_actions()
	add_action("ЗАБРАТЬ A", _aviator_cashout.bind(0), Color(0.12, 0.5, 0.24))
	add_action("ЗАБРАТЬ B", _aviator_cashout.bind(1), Color(0.12, 0.4, 0.62))
	while aviator_multiplier < aviator_crash and (aviator_active[0] or aviator_active[1]):
		await wait(0.09)
		aviator_multiplier = minf(10000.0, aviator_multiplier * 1.045)
		var history: Array = GameState.flags.get("aviator_history", [])
		var history_text := " · ".join(PackedStringArray(history.slice(0, 3))) if not history.is_empty() else "пусто"
		_set_result("✈ %.2fx" % aviator_multiplier, "A %s · B %s\nСтавки %s / %s\nИстория: %s" % ["LIVE" if aviator_active[0] else "PAID", "LIVE" if aviator_active[1] else "PAID", GameState.fmt(stake_a), GameState.fmt(stake_b), history_text])
	if aviator_active[0] or aviator_active[1]:
		_set_result("💥 CRASH x%.2f" % aviator_crash, "Не забранные ставки сгорели")
		lose_fx("Авиатор упал")
	else:
		_set_result("ОБЕ СТАВКИ ЗАБРАНЫ", "Раунд завершён")
	_history_add("aviator_history", "%.2fx" % aviator_crash)
	await wait(0.6)
	end_round()
	_setup_actions()


func _aviator_cashout(index: int) -> void:
	if index < 0 or index > 1 or not aviator_active[index]:
		return
	aviator_active[index] = false
	pay(aviator_stakes[index] * aviator_multiplier, "AVIATOR %s x%.2f" % ["A" if index == 0 else "B", aviator_multiplier])
	_set_result("A %s · B %s" % ["PAID" if not aviator_active[0] else "LIVE", "PAID" if not aviator_active[1] else "LIVE"], "Коэффициент %.2fx" % aviator_multiplier)


# ── SIC BO ──────────────────────────────────────────────────────────────────
func _play_sicbo() -> void:
	if not take_bet():
		return
	var dice := [randi_range(1, 6), randi_range(1, 6), randi_range(1, 6)]
	var total: int = dice[0] + dice[1] + dice[2]
	var triple: bool = dice[0] == dice[1] and dice[1] == dice[2]
	var pair: bool = dice[0] == dice[1] or dice[1] == dice[2] or dice[0] == dice[2]
	var choice := _selected()
	var multiplier := 0.0
	if choice.begins_with("Сумма"):
		var target := int(choice.get_slice(" ", 1))
		var odds := {4: 60.0, 5: 30.0, 6: 17.0, 7: 12.0, 8: 8.0, 9: 6.0, 10: 6.0, 11: 6.0, 12: 6.0, 13: 8.0, 14: 12.0, 15: 17.0, 16: 30.0, 17: 60.0}
		if total == target and not triple:
			multiplier = float(odds.get(target, 0.0))
	elif choice == "Дубль" and pair and not triple:
		multiplier = 2.3
	elif choice == "Трипл" and triple:
		multiplier = 30.0
	elif choice == "Больше 10" and total > 10 and not triple:
		multiplier = 1.9
	elif choice == "Меньше 11" and total < 11 and not triple:
		multiplier = 1.9
	_set_result("⚄ %d   ⚄ %d   ⚄ %d" % [dice[0], dice[1], dice[2]], "Сумма %d · %s" % [total, choice])
	if multiplier > 0.0:
		await _finish_win(bet * multiplier, "SIC BO x%.1f" % multiplier)
	else:
		await _finish_loss("Ставка не сыграла")


# ── SCRATCH CARD ────────────────────────────────────────────────────────────
func _play_scratch() -> void:
	if not take_bet():
		return
	var symbols := ["0.5x", "0.7x", "0.8x", "0.9x", "1.0x", "1.1x", "1.2x", "1.5x", "2x", "3x", "5x", "10x"]
	scratch_symbols.clear()
	scratch_open.clear()
	scratch_count = 0
	scratch_active = true
	for index in range(9):
		scratch_symbols.append(str(symbols[randi_range(0, symbols.size() - 1)]))
		scratch_open.append(false)
		scratch_cells[index].text = "✦"
		scratch_cells[index].disabled = false
	_set_result("СОТРИ ЗАЩИТНЫЙ СЛОЙ", "Открыто 0 / 9 · проведи пальцем")
	clear_actions()
	add_action("ОТКРЫТЬ ВСЁ", _scratch_reveal_all)


func _input(event: InputEvent) -> void:
	if mode_key != "scratch" or not scratch_active:
		return
	var point := Vector2.ZERO
	var reveal := false
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		point = touch.position
		reveal = touch.pressed
	elif event is InputEventScreenDrag:
		point = (event as InputEventScreenDrag).position
		reveal = true
	elif event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		point = mouse.position
		reveal = mouse.button_index == MOUSE_BUTTON_LEFT and mouse.pressed
	elif event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		point = motion.position
		reveal = (motion.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0
	if not reveal:
		return
	for index in range(scratch_cells.size()):
		if scratch_cells[index].get_global_rect().has_point(point):
			_scratch_reveal(index)
			get_viewport().set_input_as_handled()
			return


func _scratch_reveal(index: int) -> void:
	if not scratch_active or index < 0 or index >= 9 or scratch_open[index]:
		return
	scratch_open[index] = true
	scratch_count += 1
	scratch_cells[index].text = scratch_symbols[index]
	scratch_cells[index].disabled = true
	_set_result("VIP SCRATCH", "Открыто %d / 9" % scratch_count)
	Sfx.sfx("card")
	if scratch_count >= 9:
		_scratch_resolve()


func _scratch_reveal_all() -> void:
	for index in range(9):
		_scratch_reveal(index)
		await wait(0.04)


func _scratch_resolve() -> void:
	scratch_active = false
	var counts: Dictionary = {}
	for symbol in scratch_symbols:
		counts[symbol] = int(counts.get(symbol, 0)) + 1
	var best_count := 0
	var best_value := 0.0
	for symbol in counts.keys():
		var current_count := int(counts[symbol])
		var current_value := str(symbol).trim_suffix("x").to_float()
		if current_count > best_count or (current_count == best_count and current_value > best_value):
			best_count = current_count
			best_value = current_value
	_set_result("СОВПАДЕНИЙ %d · %s" % [best_count, "WIN" if best_count >= 3 else "NO WIN"], "Три одинаковых символа")
	if best_count >= 3:
		pay(bet * best_value, "SCRATCH x%.1f" % best_value)
	else:
		lose_fx("Нет трёх одинаковых")
	get_tree().create_timer(0.5).timeout.connect(_scratch_finish, CONNECT_ONE_SHOT)


func _scratch_finish() -> void:
	end_round()
	_setup_actions()


# ── PENALTY ─────────────────────────────────────────────────────────────────
func _play_penalty() -> void:
	if not take_bet():
		return
	var chosen := selector.selected
	var keeper := randi_range(0, 4)
	var streak := int(GameState.flags.get("penalty_streak", 0))
	if chosen != keeper:
		streak += 1
		GameState.flags["penalty_streak"] = streak
		var multiplier := pow(1.2, float(streak))
		_set_result("ГООООЛ! ⚽", "Вратарь прыгнул в другой угол · серия %d" % streak)
		await _finish_win(bet * multiplier, "PENALTY x%.2f" % multiplier)
	else:
		GameState.flags["penalty_streak"] = 0
		_set_result("СЕЙВ ВРАТАРЯ", "Удар прочитан")
		await _finish_loss("Пенальти отражён")


# ── BLACKJACK PRO ───────────────────────────────────────────────────────────
func _bj_new_deck() -> void:
	bj_deck.clear()
	for _suit in range(4):
		for rank in range(2, 15):
			bj_deck.append(rank)
	bj_deck.shuffle()


func _bj_draw() -> int:
	if bj_deck.is_empty():
		_bj_new_deck()
	return bj_deck.pop_back()


func _bj_total(hand: Array) -> int:
	var total := 0
	var aces := 0
	for raw in hand:
		var value := int(raw)
		if value == 14:
			total += 11
			aces += 1
		else:
			total += mini(value, 10)
	while total > 21 and aces > 0:
		total -= 10
		aces -= 1
	return total


func _bj_is_natural(hand: Array) -> bool:
	return hand.size() == 2 and _bj_total(hand) == 21


func _bj_deal() -> void:
	if not take_bet():
		return
	_bj_new_deck()
	bj_dealer = [_bj_draw(), _bj_draw()]
	bj_hands = [[_bj_draw(), _bj_draw()]]
	bj_stakes = [bet]
	bj_hand_index = 0
	bj_insurance = 0.0
	bj_split_used = false
	_bj_update_view(false)
	if bj_dealer[0] == 14:
		clear_actions()
		add_action("INSURANCE", _bj_insure)
		add_action("БЕЗ СТРАХОВКИ", _bj_decline_insurance)
	else:
		await _bj_actions()


func _bj_update_view(reveal: bool) -> void:
	var hand: Array = bj_hands[bj_hand_index] if not bj_hands.is_empty() else []
	var player_text := " · ".join(PackedStringArray(hand.map(func(card): return _rank_name(int(card)))))
	var dealer_text := " · ".join(PackedStringArray(bj_dealer.map(func(card): return _rank_name(int(card)))))
	if not reveal and not bj_dealer.is_empty():
		dealer_text = _rank_name(bj_dealer[0]) + " · ??"
	_set_result("ТЫ: %s = %d" % [player_text, _bj_total(hand)], "ДИЛЕР: %s\nРУКА %d / %d" % [dealer_text, bj_hand_index + 1, bj_hands.size()])


func _bj_decline_insurance() -> void:
	if _bj_total(bj_dealer) == 21:
		if _bj_is_natural(bj_hands[0]):
			GameState.add_balance(bet)
			await wait(0.5)
			end_round()
			_setup_actions()
		else:
			await _finish_loss("Дилер собрал блэкджек")
	else:
		await _bj_actions()


func _bj_insure() -> void:
	bj_insurance = bet * 0.5
	if not spend(bj_insurance):
		return
	if _bj_total(bj_dealer) == 21:
		pay(bj_insurance * 3.0, "INSURANCE 2:1")
		if _bj_is_natural(bj_hands[0]):
			GameState.add_balance(bet)
		await wait(0.5)
		end_round()
		_setup_actions()
	else:
		toast("Страховка проиграла · игра продолжается")
		await _bj_actions()


func _bj_actions() -> void:
	if _bj_is_natural(bj_hands[bj_hand_index]):
		await _bj_next_hand()
		return
	clear_actions()
	add_action("HIT", _bj_hit)
	add_action("STAND", _bj_stand)
	if bj_hands[bj_hand_index].size() == 2:
		var double_button := add_action("DOUBLE", _bj_double, Color(0.5, 0.34, 0.07))
		double_button.disabled = GameState.balance < bj_stakes[bj_hand_index]
		if not bj_split_used and bj_hands.size() == 1 and bj_hands[0][0] == bj_hands[0][1]:
			var split_button := add_action("SPLIT", _bj_split, Color(0.1, 0.4, 0.62))
			split_button.disabled = GameState.balance < bet
	_bj_update_view(false)


func _bj_hit() -> void:
	bj_hands[bj_hand_index].append(_bj_draw())
	if _bj_total(bj_hands[bj_hand_index]) >= 21:
		await _bj_next_hand()
	else:
		await _bj_actions()


func _bj_stand() -> void:
	await _bj_next_hand()


func _bj_double() -> void:
	var current_stake: float = bj_stakes[bj_hand_index]
	if not spend(current_stake):
		return
	bj_stakes[bj_hand_index] = current_stake * 2.0
	bj_hands[bj_hand_index].append(_bj_draw())
	await _bj_next_hand()


func _bj_split() -> void:
	if not spend(bet):
		return
	var original: Array = bj_hands[0]
	bj_hands = [[original[0], _bj_draw()], [original[1], _bj_draw()]]
	bj_stakes = [bet, bet]
	bj_split_used = true
	bj_hand_index = 0
	await _bj_actions()


func _bj_next_hand() -> void:
	if bj_hand_index + 1 < bj_hands.size():
		bj_hand_index += 1
		await _bj_actions()
		return
	await _bj_dealer_play()


func _bj_dealer_play() -> void:
	while _bj_total(bj_dealer) < 17:
		bj_dealer.append(_bj_draw())
		await wait(0.2)
	_bj_update_view(true)
	var payout := 0.0
	var any_win := false
	for index in range(bj_hands.size()):
		var player_total := _bj_total(bj_hands[index])
		var dealer_total := _bj_total(bj_dealer)
		var stake: float = bj_stakes[index]
		if player_total <= 21:
			if dealer_total > 21 or player_total > dealer_total:
				payout += stake * (2.5 if _bj_is_natural(bj_hands[index]) and not bj_split_used else 2.0)
				any_win = true
			elif player_total == dealer_total:
				payout += stake
	if payout > 0.0:
		await _finish_win(payout, "BLACKJACK PRO" if any_win else "PUSH")
	else:
		await _finish_loss("Дилер сильнее")


# ── TEXAS HOLD'EM ───────────────────────────────────────────────────────────
func _holdem_new_deck() -> void:
	holdem_deck.clear()
	for suit in range(4):
		for rank in range(2, 15):
			holdem_deck.append(Vector2i(rank, suit))
	holdem_deck.shuffle()


func _holdem_draw() -> Vector2i:
	if holdem_deck.is_empty():
		_holdem_new_deck()
	return holdem_deck.pop_back()


func _card_name(card: Vector2i) -> String:
	var suits := ["♠", "♥", "♦", "♣"]
	return "%s%s" % [_rank_name(card.x), suits[card.y]]


func _holdem_start() -> void:
	if not take_bet():
		return
	_holdem_new_deck()
	holdem_player = [_holdem_draw(), _holdem_draw()]
	holdem_dealer = [_holdem_draw(), _holdem_draw()]
	holdem_board.clear()
	holdem_phase = 0
	holdem_call_paid = false
	_holdem_view(false)
	_holdem_actions()


func _holdem_view(reveal: bool) -> void:
	var player_text := "%s %s" % [_card_name(holdem_player[0]), _card_name(holdem_player[1])]
	var dealer_text := "%s %s" % [_card_name(holdem_dealer[0]), _card_name(holdem_dealer[1])] if reveal else "🂠 🂠"
	var board_text := " ".join(PackedStringArray(holdem_board.map(func(card): return _card_name(card))))
	var phases := ["PREFLOP", "FLOP", "TURN", "RIVER", "SHOWDOWN"]
	_set_result("ТЫ: %s" % player_text, "%s\nДИЛЕР: %s\nBOARD: %s" % [phases[holdem_phase], dealer_text, board_text])


func _holdem_actions() -> void:
	clear_actions()
	add_action("CALL" if not holdem_call_paid else "ДАЛЬШЕ", _holdem_call, Color(0.12, 0.45, 0.25))
	add_action("FOLD", _holdem_fold, Color(0.48, 0.12, 0.12))


func _holdem_call() -> void:
	if holdem_phase == 0 and not holdem_call_paid:
		if not spend(bet):
			return
		holdem_call_paid = true
	if holdem_phase == 0:
		holdem_board = [_holdem_draw(), _holdem_draw(), _holdem_draw()]
	elif holdem_phase <= 2:
		holdem_board.append(_holdem_draw())
	holdem_phase += 1
	if holdem_phase >= 4:
		await _holdem_showdown()
	else:
		_holdem_view(false)
		_holdem_actions()


func _holdem_fold() -> void:
	await _finish_loss("Ты сбросил карты")


func _rank_name(rank: int) -> String:
	if rank == 14: return "A"
	if rank == 13: return "K"
	if rank == 12: return "Q"
	if rank == 11: return "J"
	return str(rank)


func _unique_sorted(values: Array[int]) -> Array[int]:
	var result: Array[int] = []
	for value in values:
		if not result.has(value):
			result.append(value)
	return result


func _score_five(cards: Array) -> int:
	var ranks: Array[int] = []
	var counts: Dictionary = {}
	var suit := -1
	var flush := true
	for raw in cards:
		var card: Vector2i = raw
		ranks.append(card.x)
		counts[card.x] = int(counts.get(card.x, 0)) + 1
		if suit == -1:
			suit = card.y
		elif suit != card.y:
			flush = false
	ranks.sort()
	var unique := _unique_sorted(ranks)
	var straight := unique.size() == 5 and unique[4] - unique[0] == 4
	var straight_high := unique[4] if straight else 0
	if unique == [2, 3, 4, 5, 14]:
		straight = true
		straight_high = 5
	var pairs: Array[int] = []
	var trip_rank := 0
	var quad_rank := 0
	var singles: Array[int] = []
	for key in counts.keys():
		var rank := int(key)
		match int(counts[key]):
			4: quad_rank = rank
			3: trip_rank = rank
			2: pairs.append(rank)
			_: singles.append(rank)
	pairs.sort()
	pairs.reverse()
	singles.sort()
	singles.reverse()
	var category := 0
	var kickers: Array[int] = []
	if flush and straight:
		category = 8
		kickers = [straight_high]
	elif quad_rank > 0:
		category = 7
		kickers = [quad_rank] + singles
	elif trip_rank > 0 and not pairs.is_empty():
		category = 6
		kickers = [trip_rank, pairs[0]]
	elif flush:
		category = 5
		kickers = ranks.duplicate()
		kickers.reverse()
	elif straight:
		category = 4
		kickers = [straight_high]
	elif trip_rank > 0:
		category = 3
		kickers = [trip_rank] + singles
	elif pairs.size() >= 2:
		category = 2
		kickers = [pairs[0], pairs[1]] + singles
	elif pairs.size() == 1:
		category = 1
		kickers = [pairs[0]] + singles
	else:
		kickers = ranks.duplicate()
		kickers.reverse()
	while kickers.size() < 5:
		kickers.append(0)
	var value := category
	for index in range(5):
		value = value * 15 + kickers[index]
	return value


func _holdem_best(cards: Array) -> int:
	var best := 0
	for a in range(cards.size() - 4):
		for b in range(a + 1, cards.size() - 3):
			for c in range(b + 1, cards.size() - 2):
				for d in range(c + 1, cards.size() - 1):
					for e in range(d + 1, cards.size()):
						best = maxi(best, _score_five([cards[a], cards[b], cards[c], cards[d], cards[e]]))
	return best


func _holdem_showdown() -> void:
	var player_cards: Array = []
	player_cards.append_array(holdem_player)
	player_cards.append_array(holdem_board)
	var dealer_cards: Array = []
	dealer_cards.append_array(holdem_dealer)
	dealer_cards.append_array(holdem_board)
	var player_score := _holdem_best(player_cards)
	var dealer_score := _holdem_best(dealer_cards)
	_holdem_view(true)
	if player_score > dealer_score:
		await _finish_win(bet * 3.9, "HOLD'EM WIN")
	elif player_score == dealer_score:
		await _finish_win(bet * 2.0, "HOLD'EM PUSH")
	else:
		await _finish_loss("Дилер собрал сильнее")


# ── CASINO WAR ──────────────────────────────────────────────────────────────
func _war_start() -> void:
	war_pot = bet
	war_depth = 0
	if not take_bet():
		return
	_war_draw()


func _war_draw() -> void:
	var player_card := randi_range(2, 14)
	var dealer_card := randi_range(2, 14)
	_set_result("ТЫ %s  ·  ДИЛЕР %s" % [_rank_name(player_card), _rank_name(dealer_card)], "CASINO WAR · УРОВЕНЬ ВОЙНЫ %d" % war_depth)
	if player_card > dealer_card:
		await _finish_win(war_pot * 2.0, "CASINO WAR")
	elif player_card < dealer_card:
		await _finish_loss("Дилер старше")
	elif war_depth >= 2:
		await _finish_win(war_pot, "ВОЗВРАТ ПОСЛЕ ТРЁХ НИЧЬИХ")
	else:
		clear_actions()
		add_action("ВОЙНА · ДОБАВИТЬ СТАВКУ", _war_continue, Color(0.58, 0.25, 0.08))
		add_action("СДАТЬСЯ · ПОЛОВИНА", _war_surrender)
		_set_result("НИЧЬЯ! WAR!", "Добавь ещё одну ставку или сдайся")


func _war_continue() -> void:
	if not spend(bet):
		return
	war_pot += bet
	war_depth += 1
	await wait(0.25)
	await _war_draw()


func _war_surrender() -> void:
	await _finish_win(war_pot * 0.5, "ВОЗВРАТ ПОЛОВИНЫ")


func _play_war() -> void:
	if not take_bet():
		return
	war_pot = bet
	war_depth = 0
	await _war_draw()


# ── RED DOG ─────────────────────────────────────────────────────────────────
func _play_reddog() -> void:
	if not take_bet():
		return
	var first := randi_range(2, 14)
	var second := randi_range(2, 14)
	if first == second:
		_set_result("ПАРА %s" % _rank_name(first), "PUSH · ставка возвращена")
		await _finish_win(bet, "RED DOG PUSH")
		return
	if first > second:
		var temporary := first
		first = second
		second = temporary
	var gap := second - first - 1
	if gap <= 0:
		await _finish_win(bet, "СОСЕДНИЕ КАРТЫ · PUSH")
		return
	var third := randi_range(2, 14)
	var success := third > first and third < second
	var multiplier := 12.0 if gap == 1 else 6.0 if gap == 2 else 4.0 if gap == 3 else 3.0 if gap == 4 else 2.0
	_set_result("%s · %s · %s" % [_rank_name(first), _rank_name(second), _rank_name(third)], "Разрыв %d · x%.2f" % [gap, multiplier])
	if success:
		await _finish_win(bet * multiplier, "RED DOG x%.2f" % multiplier)
	else:
		await _finish_loss("Третья карта вне диапазона")


# ── CRAZY WHEEL ─────────────────────────────────────────────────────────────
func _play_wheel() -> void:
	if not take_bet():
		return
	var sectors := [0.0, 0.5, 0.0, 1.0, 2.0, 0.0, 3.0, 0.5, 5.0, 0.0, 2.0, 10.0, 0.0, 1.0, 0.0, 25.0]
	var index := randi_range(0, sectors.size() - 1)
	var multiplier: float = sectors[index]
	if index in [3, 7, 11]:
		multiplier *= randf_range(1.0, 2.0)
	_set_result("◉  %s" % ("BONUS" if index in [3, 7, 11] else "x%.2f" % multiplier), "Сектор %d / 16" % (index + 1))
	if multiplier <= 0.0:
		await _finish_loss("Пустой сектор")
	elif index in [3, 7, 11]:
		pending_payout = bet * multiplier
		clear_actions()
		add_action("ЗАБРАТЬ", _wheel_collect, Color(0.1, 0.5, 0.2))
		add_action("РИСКОВАТЬ · X2", _wheel_double, Color(0.58, 0.28, 0.06))
	else:
		await _finish_win(bet * multiplier, "CRAZY WHEEL")


func _wheel_collect() -> void:
	if pending_payout <= 0.0:
		return
	var payout := pending_payout
	pending_payout = 0.0
	await _finish_win(payout, "CRAZY WHEEL · ЗАБРАНО")


func _wheel_double() -> void:
	if pending_payout <= 0.0:
		return
	var payout := pending_payout
	pending_payout = 0.0
	if randf() < 0.5:
		await _finish_win(payout * 2.0, "CRAZY WHEEL · X2")
	else:
		await _finish_loss("Удвоение не прошло")


# ── 10-STEP STAIRWAY ────────────────────────────────────────────────────────
func _start_stairs() -> void:
	if not take_bet():
		return
	active_run = true
	run_floor = 0
	run_multiplier = 1.0
	_set_result("ЭТАЖ 1 / 10", "Выбери дверь · или забери после успеха")
	_update_stairs_actions()


func _update_stairs_actions() -> void:
	clear_actions()
	add_action("ОТКРЫТЬ ДВЕРЬ", _stairs_step, Color(0.12, 0.42, 0.65))
	if run_floor > 0:
		add_action("ЗАБРАТЬ X%.2f" % run_multiplier, _stairs_cashout, Color(0.1, 0.5, 0.2))


func _stairs_step() -> void:
	if not active_run:
		return
	var safe_doors: Array[int] = [randi_range(0, 2)]
	if randf() < 0.32:
		var second := randi_range(0, 2)
		if second != safe_doors[0]:
			safe_doors.append(second)
	if safe_doors.has(selector.selected):
		run_floor += 1
		run_multiplier *= 1.3 if safe_doors.size() == 1 else 1.62
		_set_result("ЭТАЖ %d / 10 · SAFE" % run_floor, "Множитель X%.2f · безопасных дверей %d" % [run_multiplier, safe_doors.size()])
		if run_floor >= 10:
			active_run = false
			await _finish_win(bet * run_multiplier, "DRAGON TOWER")
		else:
			_update_stairs_actions()
	else:
		active_run = false
		await _finish_loss("Ловушка на этаже %d" % (run_floor + 1))


func _stairs_cashout() -> void:
	if not active_run or run_floor <= 0:
		return
	active_run = false
	await _finish_win(bet * run_multiplier, "ЛЕСТНИЦА · ЗАБРАНО")


# ── COIN STREAK ─────────────────────────────────────────────────────────────
func _start_coin_streak() -> void:
	if not take_bet():
		return
	active_run = true
	run_bank = bet
	run_safe = 0
	_set_result("🪙 X1", "Выбери сторону монеты")
	_update_coin_actions()


func _update_coin_actions() -> void:
	clear_actions()
	add_action("ОРЁЛ", _coin_guess.bind(true))
	add_action("РЕШКА", _coin_guess.bind(false))
	if run_safe > 0:
		add_action("ЗАБРАТЬ %s" % GameState.fmt(run_bank), _coin_cashout, Color(0.1, 0.5, 0.2))


func _coin_guess(guess: bool) -> void:
	if not active_run:
		return
	var result := randf() < 0.48
	if result == guess:
		run_safe += 1
		run_bank = minf(MAX_PAYOUT, run_bank * 2.0)
		_set_result("ОРЁЛ" if result else "РЕШКА", "Серия %d · банк %s" % [run_safe, GameState.fmt(run_bank)])
		_update_coin_actions()
	else:
		active_run = false
		await _finish_loss("Монета проиграна")


func _coin_cashout() -> void:
	if not active_run or run_safe <= 0:
		return
	active_run = false
	await _finish_win(run_bank, "COIN STREAK · %d" % run_safe)


# ── LOTTERY 6/36 ────────────────────────────────────────────────────────────
func _play_lottery() -> void:
	if not take_bet():
		return
	var stake := bet
	if selector.selected == 1:
		if not spend(bet):
			GameState.add_balance(bet)
			return
		stake *= 2.0
	var ticket: Array[int] = []
	var draws: Array[int] = []
	while ticket.size() < 6:
		var number := randi_range(1, 36)
		if not ticket.has(number): ticket.append(number)
	while draws.size() < 6:
		var number := randi_range(1, 36)
		if not draws.has(number): draws.append(number)
	var hits := 0
	for number in ticket:
		if draws.has(number): hits += 1
	var payouts := {3: 1.5, 4: 8.0, 5: 80.0, 6: 2500.0}
	var multiplier := float(payouts.get(hits, 0.0))
	_set_result("ПОПАДАНИЯ %d / 6" % hits, "Билет %s\nТираж %s" % [_join_numbers(ticket), _join_numbers(draws)])
	if multiplier > 0.0:
		await _finish_win(stake * multiplier, "LOTTERY x%.1f" % multiplier)
	else:
		await _finish_loss("Мимо тиража")


func _join_numbers(values: Array) -> String:
	var output := PackedStringArray()
	for value in values:
		output.append(str(value))
	return " · ".join(output)


# ── JAPANESE PACHINKO ────────────────────────────────────────────────────────
func _play_pachinko() -> void:
	if not take_bet():
		return
	var pockets := [19.8, 4.95, 2.31, 1.155, 0.5775, 0.2475, 0.5775, 1.155, 2.31, 4.95, 19.8]
	var outcomes: Array[int] = []
	var total := 0.0
	for ball in range(5):
		var pocket := 0
		for step in range(10):
			pocket += randi_range(0, 1)
		outcomes.append(pocket)
		total += float(pockets[pocket])
	var average := total / 5.0
	_set_result("●  ●  ●  ●  ●", "Лунки %s\nСредняя выплата X%.2f" % [_join_numbers(outcomes), average])
	if average > 0.0:
		await _finish_win(bet * average, "PACHINKO x%.2f" % average)
	else:
		await _finish_loss("Все шары в нулевой лунке")


# ── DICE SLIDER ─────────────────────────────────────────────────────────────
func _dice_chance_changed(value: float) -> void:
	if detail_label != null:
		detail_label.text = "Шанс %.0f%% · выплата X%.2f" % [value, 0.97 * 100.0 / value]


func _play_dice_slider() -> void:
	if not take_bet():
		return
	var chance := slider.value if slider != null else 50.0
	var roll := randf() * 100.0
	var multiplier := 0.97 * 100.0 / chance
	_set_result("БРОСОК %.2f" % roll, "Порог %.0f%% · шанс %.0f%% · X%.2f" % [chance, chance, multiplier])
	if roll < chance:
		await _finish_win(bet * multiplier, "DICE SLIDER")
	else:
		await _finish_loss("Не пробил порог")


# ── DIAMONDS POKER ──────────────────────────────────────────────────────────
func _play_diamonds() -> void:
	if not take_bet():
		return
	var ranks: Array[int] = []
	var suits: Array[int] = []
	for index in range(5):
		ranks.append(randi_range(2, 14))
		suits.append(randi_range(0, 3))
	var counts: Dictionary = {}
	for rank in ranks:
		counts[rank] = int(counts.get(rank, 0)) + 1
	var count_values: Array = counts.values()
	count_values.sort()
	var flush := true
	for suit in suits:
		if suit != suits[0]: flush = false
	var multiplier := 0.0
	var label := "НЕТ КОМБИНАЦИИ"
	if count_values == [1, 4]:
		multiplier = 20.0
		label = "КАРЕ"
	elif count_values == [2, 3]:
		multiplier = 8.0
		label = "ФУЛЛ-ХАУС"
	elif flush:
		multiplier = 7.0
		label = "ФЛЕШ"
	elif count_values == [1, 1, 3]:
		multiplier = 4.0
		label = "СЕТ"
	elif count_values == [1, 2, 2]:
		multiplier = 2.5
		label = "ДВЕ ПАРЫ"
	elif count_values == [1, 1, 1, 2]:
		multiplier = 1.8
		label = "ПАРА"
	_set_result("💎 %s" % _join_numbers(ranks), "%s · масти %s" % [label, _join_numbers(suits)])
	if multiplier > 0.0:
		await _finish_win(bet * multiplier, "DIAMONDS x%.1f" % multiplier)
	else:
		await _finish_loss("Комбинация не собрана")


# ── ROCK PAPER SCISSORS ─────────────────────────────────────────────────────
func _play_rps() -> void:
	if not take_bet():
		return
	var player := selector.selected
	var boss := randi_range(0, 2)
	var names := ["КАМЕНЬ", "НОЖНИЦЫ", "БУМАГА"]
	var result := (player - boss + 3) % 3
	_set_result("%s  VS  %s" % [names[player], names[boss]], "БОСС КЛУБА")
	if result == 0:
		await _finish_win(bet, "НИЧЬЯ · PUSH")
	elif result == 2:
		var streak := int(GameState.flags.get("rps_streak", 0)) + 1
		GameState.flags["rps_streak"] = streak
		var multiplier := 2.8 * pow(1.5, float(streak - 1))
		await _finish_win(bet * multiplier, "RPS STREAK %d" % streak)
	else:
		GameState.flags["rps_streak"] = 0
		await _finish_loss("Босс прочитал ход")


# ── RUSSIAN ROULETTE ────────────────────────────────────────────────────────
func _start_roulette() -> void:
	if not take_bet():
		return
	var ammo := clampi(selector.selected + 1, 1, 5)
	run_mines.clear()
	while run_mines.size() < ammo:
		var chamber := randi_range(0, 5)
		if not run_mines.has(chamber): run_mines.append(chamber)
	run_safe = 0
	run_floor = randi_range(0, 5)
	active_run = true
	_set_result("БАРАБАН ЗАРЯЖЕН", "%d патрон(а) · 6 камор" % ammo)
	clear_actions()
	add_action("НАЖАТЬ НА СПУСК", _roulette_pull, Color(0.52, 0.08, 0.08))


func _roulette_pull() -> void:
	if not active_run:
		return
	var chamber := run_floor
	run_floor = (run_floor + 1) % 6
	if run_mines.has(chamber):
		active_run = false
		_set_result("💥 ВЫСТРЕЛ", "Холостых спусков %d" % run_safe)
		await _finish_loss("Патрон в каморе")
		return
	run_safe += 1
	var multiplier := pow(1.16, float(run_safe))
	_set_result("ЩЁЛК! ХОЛОСТОЙ", "Безопасных спусков %d · X%.2f" % [run_safe, multiplier])
	clear_actions()
	add_action("ЕЩЁ РАЗ", _roulette_pull)
	add_action("ЗАБРАТЬ X%.2f" % multiplier, _roulette_cashout, Color(0.1, 0.5, 0.2))


func _roulette_cashout() -> void:
	if not active_run or run_safe <= 0:
		return
	active_run = false
	await _finish_win(bet * pow(1.16, float(run_safe)), "RUSSIAN ROULETTE")


# ── GOAL MINES ───────────────────────────────────────────────────────────────
func _start_goal() -> void:
	if not take_bet():
		return
	match selector.selected:
		0:
			run_columns = 3
			run_rows = 4
		1:
			run_columns = 4
			run_rows = 7
		_:
			run_columns = 5
			run_rows = 10
	if secondary_selector != null:
		secondary_selector.clear()
		for index in range(run_columns):
			secondary_selector.add_item("Клетка %d" % (index + 1))
			secondary_selector.select(0)
	run_floor = 0
	run_multiplier = 1.0
	active_run = true
	_set_result("ПОЛЕ %d × %d" % [run_columns, run_rows], "Ряд 1 · обходи мины")
	_update_goal_actions()


func _update_goal_actions() -> void:
	clear_actions()
	add_action("ПРОВЕРИТЬ КЛЕТКУ", _goal_step)
	if run_floor > 0:
		add_action("ЗАБРАТЬ X%.2f" % run_multiplier, _goal_cashout, Color(0.1, 0.5, 0.2))


func _goal_step() -> void:
	if not active_run:
		return
	var mine_count := 1 if run_columns == 3 else 2
	var mines: Array[int] = []
	while mines.size() < mine_count:
		var mine := randi_range(0, run_columns - 1)
		if not mines.has(mine): mines.append(mine)
	var selected := clampi(secondary_selector.selected, 0, run_columns - 1)
	if mines.has(selected):
		active_run = false
		await _finish_loss("Мина на ряду %d" % (run_floor + 1))
		return
	run_floor += 1
	var safe_count := run_columns - mine_count
	run_multiplier *= 0.97 * float(run_columns) / float(safe_count)
	_set_result("✓ SAFE · %d / %d" % [run_floor, run_rows], "Множитель X%.2f" % run_multiplier)
	if run_floor >= run_rows:
		active_run = false
		await _finish_win(bet * run_multiplier, "GOAL MINES")
	else:
		_update_goal_actions()


func _goal_cashout() -> void:
	if not active_run or run_floor <= 0:
		return
	active_run = false
	await _finish_win(bet * run_multiplier, "GOAL · CASH OUT")


# ── BALLOON ─────────────────────────────────────────────────────────────────
func _balloon_start() -> void:
	if balloon_held:
		return
	if not take_bet():
		return
	balloon_held = true
	balloon_size = 0.0
	_set_result("🎈", "НАДУВАНИЕ · НЕ ПЕРЕДЕРЖИ")


func _balloon_release() -> void:
	if not balloon_held:
		return
	balloon_held = false
	var multiplier := 1.0 + balloon_size * 0.9
	_set_result("🎈 X%.2f" % multiplier, "Шар удержался")
	pay(bet * multiplier, "BALLOON")
	end_round()
	_setup_actions()


func _process(delta: float) -> void:
	if mode_key != "balloon" or not balloon_held or not busy:
		return
	balloon_size += delta
	var multiplier := 1.0 + balloon_size * 0.9
	_set_result("🎈", "Размер %.1f · X%.2f" % [balloon_size, multiplier])
	var pop_chance := (0.012 + balloon_size * balloon_size * 0.018) * delta
	if randf() < pop_chance:
		balloon_held = false
		_set_result("💥 ЛОПНУЛ!", "Слишком долго держал")
		lose_fx("Шар лопнул")
		end_round()
		_setup_actions()


# ── FISH HUNTER ─────────────────────────────────────────────────────────────
func _start_fishing() -> void:
	if not take_bet():
		return
	run_shots = 5
	run_pot = 0.0
	_set_result("🎯 5 ВЫСТРЕЛОВ", "Выбери цель и стреляй")
	clear_actions()
	add_action("СТРЕЛЯТЬ", _fishing_shoot, Color(0.12, 0.42, 0.6))


func _fishing_shoot() -> void:
	if run_shots <= 0:
		return
	run_shots -= 1
	var roll := randi_range(0, 99)
	var multiplier := 0.0
	var target_name := "Обычная рыба"
	if roll < 60:
		multiplier = 0.6
		target_name = "Серебряная рыба"
	elif roll < 88:
		multiplier = 1.5
		target_name = "Золотая рыба"
	elif roll < 98:
		multiplier = 3.0
		target_name = "Рыба-меч"
	else:
		multiplier = 12.0
		target_name = "АКУЛА-БОСС"
	var chosen := selector.selected
	var hit := chosen == 3 or (chosen == 0 and roll < 60) or (chosen == 1 and roll >= 60 and roll < 88) or (chosen == 2 and roll >= 98)
	if hit:
		run_pot += bet * 0.2 * multiplier
	_set_result("🐟 %s" % target_name, "Попадание %s · осталось %d · банк %s" % ["ДА" if hit else "НЕТ", run_shots, GameState.fmt(run_pot)])
	if run_shots > 0:
		clear_actions()
		add_action("ЕЩЁ ВЫСТРЕЛ", _fishing_shoot)
		if run_pot > 0.0:
			add_action("ЗАБРАТЬ", _fishing_cashout, Color(0.1, 0.5, 0.2))
	else:
		if run_pot > 0.0:
			await _finish_win(run_pot, "FISH HUNTER")
		else:
			await _finish_loss("Рыба ушла")


func _fishing_cashout() -> void:
	if not busy or run_pot <= 0.0:
		return
	await _finish_win(run_pot, "FISH HUNTER · CASH OUT")


# ── ANDAR BAHAR ──────────────────────────────────────────────────────────────
func _play_andar_bahar() -> void:
	if not take_bet():
		return
	var deck: Array[int] = []
	for _suit in range(4):
		for rank in range(2, 15):
			deck.append(rank)
	deck.shuffle()
	var joker: Variant = deck.pop_back()
	var winning_side := ""
	var matching_card := 0
	for index in range(deck.size()):
		var side := "АНДАР" if index % 2 == 0 else "БАХАР"
		if deck[index] == joker:
			winning_side = side
			matching_card = index + 1
			break
	var chosen := _selected()
	_set_result("ДЖОКЕР %s" % _rank_name(joker), "%s · совпадение на карте %d" % [winning_side, matching_card])
	if chosen == winning_side:
		var multiplier := 1.95 if matching_card <= 8 else 1.85 if matching_card <= 16 else 1.7
		await _finish_win(bet * multiplier, "ANDAR BAHAR")
	else:
		await _finish_loss("Не та сторона")


# ── DRAGON TIGER ─────────────────────────────────────────────────────────────
func _play_dragon_tiger() -> void:
	if not take_bet():
		return
	var deck: Array[int] = []
	for _suit in range(4):
		for rank in range(2, 15):
			deck.append(rank)
	deck.shuffle()
	var dragon: Variant = deck.pop_back()
	var tiger: Variant = deck.pop_back()
	var choice := selector.selected
	var multiplier := 0.0
	if dragon == tiger and choice == 2:
		multiplier = 8.0
	elif dragon != tiger and ((choice == 0 and dragon > tiger) or (choice == 1 and tiger > dragon)):
		multiplier = 1.95
	_set_result("🐉 %s  VS  %s 🐅" % [_rank_name(dragon), _rank_name(tiger)], "Дракон %d · Тигр %d" % [dragon, tiger])
	if multiplier > 0.0:
		await _finish_win(bet * multiplier, "DRAGON TIGER x%.1f" % multiplier)
	else:
		await _finish_loss("Выбор проиграл")


# ── FIGHT ARENA ─────────────────────────────────────────────────────────────
func _play_cockfight() -> void:
	if not take_bet():
		return
	var chosen := selector.selected
	var player_hp := 100
	var rival_hp := 100
	var player_name := "КРАСНЫЙ" if chosen == 0 else "ЗОЛОТОЙ"
	var rival_name := "ЗОЛОТОЙ" if chosen == 0 else "КРАСНЫЙ"
	var turns := 0
	while player_hp > 0 and rival_hp > 0 and turns < 12:
		turns += 1
		var attack := randi_range(12, 24) if chosen == 0 else randi_range(9, 22)
		if randf() < 0.16:
			attack *= 2
		rival_hp = maxi(0, rival_hp - attack)
		if rival_hp > 0:
			var counter := randi_range(9, 22) if chosen == 0 else randi_range(12, 24)
			player_hp = maxi(0, player_hp - counter)
		await wait(0.14)
	_set_result("%s %d  ·  %s %d" % [player_name, player_hp, rival_name, rival_hp], "Ударов %d · критический шанс 16%%" % turns)
	if rival_hp <= 0:
		await _finish_win(bet * (1.8 if chosen == 0 else 2.4), "ПОБЕДА В АРЕНЕ")
	else:
		await _finish_loss("Боец проиграл")


# ── MEGA BALL ───────────────────────────────────────────────────────────────
func _play_mega_ball() -> void:
	if not take_bet():
		return
	var card: Array[int] = []
	var draws: Array[int] = []
	while card.size() < 25:
		var number := randi_range(1, 75)
		if not card.has(number): card.append(number)
	while draws.size() < 25:
		var number := randi_range(1, 75)
		if not draws.has(number): draws.append(number)
	for index in range(card.size()):
		mega_cells[index].text = "%02d" % card[index]
		mega_cells[index].add_theme_color_override("font_color", Color(0.85, 0.9, 1.0))
	var draw_set: Array[int] = []
	for index in range(draws.size()):
		draw_set.append(draws[index])
		for cell_index in range(card.size()):
			if card[cell_index] == draws[index]:
				mega_cells[cell_index].add_theme_color_override("font_color", Color(0.35, 1.0, 0.62))
		_set_result("BINGO · %d / 25" % (index + 1), "Выпал шар %02d" % draws[index])
		await wait(0.025)
	var hits := 0
	for number in card:
		if draw_set.has(number): hits += 1
	var lines := 0
	for row in range(5):
		var row_full := true
		var column_full := true
		for col in range(5):
			if not draw_set.has(card[row * 5 + col]): row_full = false
			if not draw_set.has(card[col * 5 + row]): column_full = false
		if row_full: lines += 1
		if column_full: lines += 1
	var diagonal_a := true
	var diagonal_b := true
	for index in range(5):
		if not draw_set.has(card[index * 5 + index]): diagonal_a = false
		if not draw_set.has(card[index * 5 + (4 - index)]): diagonal_b = false
	if diagonal_a: lines += 1
	if diagonal_b: lines += 1
	var bonus_values := [1.0, 1.5, 2.0, 5.0, 10.0, 25.0, 50.0, 100.0]
	var bonus := float(bonus_values[randi_range(0, bonus_values.size() - 1)])
	var multiplier := 0.0
	if lines > 0:
		multiplier = float(lines) * 2.5 * bonus
	elif hits >= 15:
		multiplier = 1.5 * bonus
	_set_result("BINGO · %d ЛИНИЙ" % lines, "Совпадений %d / 25 · бонусный шар X%.1f" % [hits, bonus])
	if multiplier > 0.0:
		await _finish_win(bet * multiplier, "MEGA BALL")
	else:
		await _finish_loss("Нет выигрышной линии")

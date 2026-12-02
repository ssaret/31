extends Node
## Глобальное состояние: баланс, уровень, сохранение, пассивный доход.

signal balance_changed(new_balance)
signal level_up(new_level)

const SAVE_PATH := "user://savegame.dat"

const MONEY_SUFFIXES := [
	"", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc",
	"Ud", "Dd", "Td", "Qad", "Qid", "Sxd", "Spd", "Ocd", "Nod", "Vg",
	"Uvg", "Dvg", "Tvg", "Qavg", "Qivg", "Sxvg", "Spvg", "Ocvg", "Novg", "Tg",
]


const LEVELS := [
	{"name": "Подпольный клуб на окраине", "short": "Окраина", "threshold": 0, "min_bet": 10, "max_bet": 100, "style": 0},
	{"name": "Неоновый бар в центре", "short": "Неон-бар", "threshold": 10000, "min_bet": 100, "max_bet": 1000, "style": 1},
	{"name": "Гранд-Отель Рояль", "short": "Рояль", "threshold": 100000, "min_bet": 1000, "max_bet": 25000, "style": 2},
	{"name": "Империя Лас-Вегаса", "short": "Вегас", "threshold": 1000000, "min_bet": 5000, "max_bet": 500000, "style": 3},
]

const PALETTES := [
	{"accent": Color(0.92, 0.72, 0.30), "panel": Color(0.07, 0.16, 0.10, 0.85), "btn": Color(0.55, 0.14, 0.12), "text": Color(1, 0.96, 0.85)},
	{"accent": Color(0.20, 0.95, 1.00), "panel": Color(0.08, 0.03, 0.18, 0.85), "btn": Color(0.55, 0.10, 0.70), "text": Color(0.95, 0.90, 1.0)},
	{"accent": Color(1.00, 0.82, 0.30), "panel": Color(0.25, 0.04, 0.10, 0.88), "btn": Color(0.50, 0.08, 0.18), "text": Color(1.0, 0.95, 0.80)},
	{"accent": Color(1.00, 0.84, 0.25), "panel": Color(0.03, 0.05, 0.16, 0.88), "btn": Color(0.10, 0.30, 0.65), "text": Color(1.0, 0.97, 0.85)},
]

# level = уровень, на котором игра открывается
const GAMES := [
	{"id": "g01", "name": "MEGAWAYS VIP", "cat": "A", "level": 1, "scene": "res://games/g01_megaways.tscn"},
	{"id": "g07", "name": "Орёл и Решка", "cat": "B", "level": 1, "scene": "res://games/g07_coinflip.tscn"},
	{"id": "g08", "name": "Кости", "cat": "B", "level": 1, "scene": "res://games/g08_dice.tscn"},
	{"id": "g16", "name": "Больше-Меньше", "cat": "C", "level": 1, "scene": "res://games/g16_hilo.tscn"},
	{"id": "g12", "name": "Напёрстки", "cat": "B", "level": 1, "scene": "res://games/g12_shell.tscn"},
	{"id": "g02", "name": "CASCADE 6", "cat": "A", "level": 2, "scene": "res://games/g02_cascade6.tscn"},
	{"id": "g09", "name": "Сапёр", "cat": "B", "level": 2, "scene": "res://games/g09_mines.tscn"},
	{"id": "g10", "name": "Crash Ракета", "cat": "B", "level": 2, "scene": "res://games/g10_crash.tscn"},
	{"id": "g13", "name": "Блэкджек", "cat": "C", "level": 2, "scene": "res://games/g13_blackjack.tscn"},
	{"id": "g19", "name": "Мини-Кено", "cat": "D", "level": 2, "scene": "res://games/g19_keno.tscn"},
	{"id": "g18", "name": "Плинко", "cat": "C", "level": 2, "scene": "res://games/g18_plinko.tscn"},
	{"id": "g03", "name": "HOLD & WIN", "cat": "A", "level": 3, "scene": "res://games/g03_holdwin.tscn"},
	{"id": "g04", "name": "BOOK OF VIP", "cat": "A", "level": 3, "scene": "res://games/g04_book_slots.tscn"},
	{"id": "g11", "name": "Колесо Фортуны", "cat": "B", "level": 3, "scene": "res://games/g11_wheel.tscn"},
	{"id": "g14", "name": "Видеопокер", "cat": "C", "level": 3, "scene": "res://games/g14_poker.tscn"},
	{"id": "g15", "name": "Баккара", "cat": "C", "level": 3, "scene": "res://games/g15_baccarat.tscn"},
	{"id": "g17", "name": "Рулетка", "cat": "C", "level": 3, "scene": "res://games/g17_roulette.tscn"},
	{"id": "g05", "name": "DRAGON TOWER", "cat": "B", "level": 4, "scene": "res://games/g05_tower.tscn"},
	{"id": "g06", "name": "LIMBO 10K", "cat": "B", "level": 4, "scene": "res://games/g06_limbo.tscn"},
	{"id": "g47", "name": "WILD JACKPOT", "cat": "A", "level": 4, "scene": "res://games/g47_wild_jackpot.tscn"},
	{"id": "g48", "name": "SUPER SCATTER", "cat": "A", "level": 4, "scene": "res://games/g48_super_scatter.tscn"},
	{"id": "g20", "name": "Lucky Darts", "cat": "D", "level": 4, "scene": "res://games/g20_darts.tscn"},
	{"id": "g21", "name": "Сейф", "cat": "D", "level": 4, "scene": "res://games/g21_vault.tscn"},
	{"id": "g22", "name": "Pixel Derby", "cat": "D", "level": 4, "scene": "res://games/g22_derby.tscn"},
	{"id": "g23", "name": "Авиатор", "cat": "B", "level": 1, "scene": "res://games/g23_aviator.tscn"},
	{"id": "g24", "name": "Сик Бо", "cat": "B", "level": 1, "scene": "res://games/g24_sicbo.tscn"},
	{"id": "g25", "name": "VIP Скретч", "cat": "D", "level": 1, "scene": "res://games/g25_scratch.tscn"},
	{"id": "g26", "name": "Серия пенальти", "cat": "D", "level": 1, "scene": "res://games/g26_penalty.tscn"},
	{"id": "g27", "name": "VIP Блэкджек Pro", "cat": "C", "level": 2, "scene": "res://games/g27_blackjack_pro.tscn"},
	{"id": "g28", "name": "Казино Холдем", "cat": "C", "level": 2, "scene": "res://games/g28_holdem.tscn"},
	{"id": "g29", "name": "Казино Война", "cat": "C", "level": 2, "scene": "res://games/g29_war.tscn"},
	{"id": "g30", "name": "Ред Дог", "cat": "C", "level": 2, "scene": "res://games/g30_reddog.tscn"},
	{"id": "g31", "name": "Crazy Wheel 2.0", "cat": "B", "level": 2, "scene": "res://games/g31_wheel_fortune.tscn"},
	{"id": "g32", "name": "Лестница в небо", "cat": "D", "level": 2, "scene": "res://games/g32_stairs.tscn"},
	{"id": "g33", "name": "Орёл-Решка Стрик", "cat": "B", "level": 1, "scene": "res://games/g33_coin_stairs.tscn"},
	{"id": "g34", "name": "Лото 6 из 36", "cat": "D", "level": 2, "scene": "res://games/g34_lottery.tscn"},
	{"id": "g35", "name": "Японский Пачинко", "cat": "A", "level": 2, "scene": "res://games/g35_pachinko.tscn"},
	{"id": "g36", "name": "Ракетные кости", "cat": "B", "level": 2, "scene": "res://games/g36_aviator_dice.tscn"},
	{"id": "g37", "name": "Diamonds Poker", "cat": "C", "level": 3, "scene": "res://games/g37_diamonds.tscn"},
	{"id": "g38", "name": "Камень-Ножницы-Бумага VIP", "cat": "D", "level": 1, "scene": "res://games/g38_rps.tscn"},
	{"id": "g39", "name": "Подпольная рулетка", "cat": "B", "level": 3, "scene": "res://games/g39_russian_roulette.tscn"},
	{"id": "g40", "name": "Минное поле Goal", "cat": "B", "level": 2, "scene": "res://games/g40_goal.tscn"},
	{"id": "g41", "name": "Надуй шар", "cat": "D", "level": 1, "scene": "res://games/g41_balloon.tscn"},
	{"id": "g42", "name": "Глубоководная охота", "cat": "D", "level": 3, "scene": "res://games/g42_fishing.tscn"},
	{"id": "g43", "name": "Андар Бахар", "cat": "C", "level": 3, "scene": "res://games/g43_andar_bahar.tscn"},
	{"id": "g44", "name": "Дракон и Тигр", "cat": "C", "level": 3, "scene": "res://games/g44_dragon_tiger.tscn"},
	{"id": "g45", "name": "Подпольная арена", "cat": "D", "level": 3, "scene": "res://games/g45_cockfight.tscn"},
	{"id": "g46", "name": "Мега Болл", "cat": "D", "level": 3, "scene": "res://games/g46_mega_ball.tscn"},
	{"id": "g49", "name": "ANCIENT GODS", "cat": "A", "level": 3, "scene": "res://games/g49_ancient_gods.tscn"},
	{"id": "g50", "name": "MEGA MONEY", "cat": "A", "level": 3, "scene": "res://games/g50_mega_money.tscn"},
	{"id": "g51", "name": "NEON RESPIN", "cat": "A", "level": 3, "scene": "res://games/g51_neon_respin.tscn"},
	{"id": "g52", "name": "JACKPOT CASCADE", "cat": "A", "level": 4, "scene": "res://games/g52_jackpot_cascade.tscn"},
]

const START_CHIPS := 1000.0
const RESCUE_CHIPS := 500.0
const FINAL_LEVEL_BONUS := 150000.0
const INCOME_PER_MIN := 3000
const INCOME_CAP_SEC := 8 * 3600

var balance: float = 0.0
var level := 1
var muted := false
var round_screen := true
var flags := {}
var levelup_pending := false  # только для показа баннера, не сохраняется
var vip_jackpot: float = 25000.0
var income_pool: float = 0.0
var income_acc := 0.0
var last_ts := 0
var _save_timer := 0.0


func _ready() -> void:
	var win := get_window().size
	var ar := float(win.x) / maxf(1.0, float(win.y))
	round_screen = ar > 0.85 and ar < 1.18
	if not load_game():
		balance = START_CHIPS
		save_game()
	if OS.has_feature("unlock_all"):
		# Тестовая веб-сборка: все уровни и игры открыты, баланс большой.
		level = LEVELS.size()
		balance = maxf(balance, 1.0e9)
		levelup_pending = false


func lvl() -> Dictionary:
	return LEVELS[level - 1]


func pal() -> Dictionary:
	return PALETTES[level - 1]


func min_bet() -> float:
	return float(lvl()["min_bet"])


func max_bet() -> float:
	return float(lvl()["max_bet"])


func next_threshold() -> int:
	if level >= LEVELS.size():
		return -1
	return int(LEVELS[level]["threshold"])


func gold_skin() -> bool:
	return level >= 4


func is_unlocked(g: Dictionary) -> bool:
	return level >= int(g["level"])


func slot_progress(slot_key: String) -> Dictionary:
	var all_progress: Dictionary = flags.get("slot_progress", {})
	var raw: Dictionary = all_progress.get(slot_key, {})
	return {"level": clampi(int(raw.get("level", 1)), 1, 10), "xp": maxi(0, int(raw.get("xp", 0)))}


func slot_xp_needed(slot_level: int) -> int:
	return 5 + maxi(0, slot_level - 1) * 4


func add_slot_xp(slot_key: String, amount: int) -> void:
	if slot_key.is_empty() or amount <= 0:
		return
	var progress := slot_progress(slot_key)
	var slot_level := int(progress["level"])
	var xp := int(progress["xp"]) + amount
	while slot_level < 10 and xp >= slot_xp_needed(slot_level):
		xp -= slot_xp_needed(slot_level)
		slot_level += 1
	if slot_level >= 10:
		xp = 0
	var all_progress: Dictionary = flags.get("slot_progress", {})
	all_progress[slot_key] = {"level": slot_level, "xp": xp}
	flags["slot_progress"] = all_progress
	save_game()


func add_balance(delta: float) -> void:
	## Денежное состояние использует 64-битный float: лимита int64 больше нет.
	if not is_finite(delta):
		return
	var updated: float = balance + delta
	if not is_finite(updated):
		updated = 1.0e308 if delta > 0.0 else 0.0
	balance = clampf(updated, 0.0, 1.0e308)
	balance_changed.emit(balance)
	if delta > 0.0:
		_check_level()


func _check_level() -> void:
	while level < LEVELS.size() and balance >= int(LEVELS[level]["threshold"]):
		level += 1
		levelup_pending = true
		if level == LEVELS.size():
			flags["campaign_complete"] = true
			balance += FINAL_LEVEL_BONUS
		level_up.emit(level)
		save_game()


func try_rescue() -> bool:
	if balance <= 0:
		add_balance(RESCUE_CHIPS)
		save_game()
		return true
	return false


func income_rate_per_sec() -> float:
	return INCOME_PER_MIN / 60.0 if level >= 4 else 0.0


func collect_income() -> float:
	var got: float = income_pool
	income_pool = 0
	if got > 0:
		add_balance(got)
		save_game()
	return got


func _process(delta: float) -> void:
	if level >= 4:
		income_acc += income_rate_per_sec() * delta
		if income_acc >= 1.0:
			var whole := int(income_acc)
			income_acc -= whole
			income_pool = minf(income_pool + float(whole), float(INCOME_PER_MIN) / 60.0 * float(INCOME_CAP_SEC))
	_save_timer += delta
	if _save_timer > 20.0:
		_save_timer = 0.0
		save_game()


func fmt(value: float) -> String:
	## Компактное форматирование сумм: K/M/B/T/Qa... и динамический scientific suffix далее.
	if not is_finite(value):
		return "∞" if value > 0.0 else "-∞"
	var sign := "-" if value < 0.0 else ""
	var scaled := absf(value)
	if scaled < 1000.0:
		if is_equal_approx(scaled, round(scaled)):
			return sign + str(int(round(scaled)))
		return sign + ("%.2f" % scaled).trim_suffix("0").trim_suffix(".")
	var suffix_index := 0
	while scaled >= 1000.0 and suffix_index < 341:
		scaled /= 1000.0
		suffix_index += 1
	var suffix := "e%d" % (suffix_index * 3)
	if suffix_index < MONEY_SUFFIXES.size():
		suffix = str(MONEY_SUFFIXES[suffix_index])
	var formatted := "%.2f" % scaled if scaled < 10.0 else "%.1f" % scaled
	if formatted.to_float() >= 1000.0:
		scaled /= 1000.0
		suffix_index += 1
		suffix = "e%d" % (suffix_index * 3)
		if suffix_index < MONEY_SUFFIXES.size():
			suffix = str(MONEY_SUFFIXES[suffix_index])
		formatted = "%.2f" % scaled if scaled < 10.0 else "%.1f" % scaled
	while formatted.ends_with("0"):
		formatted = formatted.substr(0, formatted.length() - 1)
	if formatted.ends_with("."):
		formatted = formatted.substr(0, formatted.length() - 1)
	return sign + formatted + suffix


func money_round(value: float) -> float:
	## Округление денежной выплаты во float без преобразования в int64.
	if not is_finite(value):
		return 1.0e308 if value > 0.0 else 0.0
	return maxf(0.0, floorf(value + 0.5))


func parse_amount(raw_text: String) -> float:
	## Поддерживает целые значения, десятичную точку/запятую и пробелы-разделители.
	var cleaned := raw_text.strip_edges().replace(" ", "").replace(",", ".")
	if cleaned.is_empty():
		return -1.0
	var multiplier := 1.0
	var numeric_text := cleaned
	var upper_text := cleaned.to_upper()
	for index in range(1, MONEY_SUFFIXES.size()):
		var suffix_text := str(MONEY_SUFFIXES[index]).to_upper()
		if upper_text.ends_with(suffix_text):
			numeric_text = cleaned.substr(0, cleaned.length() - suffix_text.length())
			multiplier = pow(1000.0, float(index))
			break
	if not numeric_text.is_valid_float():
		return -1.0
	var parsed := numeric_text.to_float() * multiplier
	if not is_finite(parsed) or parsed < 0.0:
		return -1.0
	return minf(parsed, 1.0e308)


func save_game() -> void:
	var d := {
		"balance": balance, "level": level, "muted": muted, "flags": flags,
		"vip_jackpot": vip_jackpot,
		"income_pool": income_pool, "round_screen": round_screen,
		"ts": int(Time.get_unix_time_from_system()),
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))
		f.close()


func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var txt := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = parsed
	balance = clampf(float(d.get("balance", 0.0)), 0.0, 1.0e308)
	level = clampi(int(d.get("level", 1)), 1, LEVELS.size())
	muted = bool(d.get("muted", false))
	flags = d.get("flags", {})
	vip_jackpot = maxf(0.0, float(d.get("vip_jackpot", 25000.0)))
	income_pool = maxf(0.0, float(d.get("income_pool", 0.0)))
	round_screen = bool(d.get("round_screen", round_screen))
	var ts := int(d.get("ts", 0))
	if level >= 4 and ts > 0:
		var away := clampi(int(Time.get_unix_time_from_system()) - ts, 0, INCOME_CAP_SEC)
		income_pool += float(away) * income_rate_per_sec()
	return true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		save_game()

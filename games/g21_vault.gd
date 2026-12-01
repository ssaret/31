extends "res://scripts/base_game.gd"
## 21. Сейф (Vault Breaker): подбери 3-значный код, подсказки «горячо / тепло / холодно».

const MULTS := [100.0, 50.0, 10.0, 2.5, 1.2, 0.6]

var digits := [0, 0, 0]
var dig_labels: Array = []
var hist: Label
var secret := [0, 0, 0]
var attempts := 0
var playing := false
var lines_txt: Array = []
var check_btn: Button


func _configure() -> void:
	title_text = "Сейф"


func build_field(f: Control) -> void:
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_top = 16
	vb.add_theme_constant_override("separation", 2)
	f.add_child(vb)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 14)
	vb.add_child(hb)
	for i in 3:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 1)
		var up := UI.button("+", Color(0.3, 0.3, 0.4), 13)
		up.custom_minimum_size = Vector2(44, 24)
		var idx := i
		up.pressed.connect(func(): _chg(idx, 1))
		col.add_child(up)
		var l := UI.label("0", 30, Color(1, 0.9, 0.4))
		l.custom_minimum_size = Vector2(44, 36)
		col.add_child(l)
		dig_labels.append(l)
		var dn := UI.button("-", Color(0.3, 0.3, 0.4), 13)
		dn.custom_minimum_size = Vector2(44, 24)
		dn.pressed.connect(func(): _chg(idx, -1))
		col.add_child(dn)
		hb.add_child(col)
	hist = UI.label("Попыток: 6. Г=горячо Т=тепло Х=холодно", 11, Color(0.85, 0.95, 1))
	hist.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hist.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(hist)
	check_btn = add_action("ВЗЛОМАТЬ", _check, Color(0.1, 0.5, 0.2))


func _chg(i: int, d: int) -> void:
	digits[i] = posmod(int(digits[i]) + d, 10)
	dig_labels[i].text = str(digits[i])
	Sfx.sfx("tick")
	Fx.vibrate(10)


func _check() -> void:
	if not playing:
		if not take_bet():
			return
		playing = true
		attempts = 0
		lines_txt.clear()
		for i in 3:
			secret[i] = randi() % 10
	attempts += 1
	var hint := ""
	var hot := 0
	for i in 3:
		var d := absi(int(digits[i]) - int(secret[i]))
		if d == 0:
			hint += "Г "
			hot += 1
		elif d <= 2:
			hint += "Т "
		else:
			hint += "Х "
	lines_txt.append("%d%d%d  ->  %s" % [digits[0], digits[1], digits[2], hint])
	var show: Array = lines_txt.slice(maxi(0, lines_txt.size() - 4))
	hist.text = "\n".join(show) + "\nПопыток осталось: %d" % (6 - attempts)
	if hot == 3:
		playing = false
		var m: float = MULTS[attempts - 1]
		Fx.shake(cam, 6.0, 0.4)
		pay(GameState.money_round(bet * m), "сейф открыт x%s" % str(m))
		await wait(1.4)
		end_round()
		hist.text = "Новая попытка? Жми ВЗЛОМАТЬ"
	elif attempts >= 6:
		playing = false
		lose_fx("Код был %d%d%d" % [secret[0], secret[1], secret[2]])
		await wait(1.6)
		end_round()
		hist.text = "Новая попытка? Жми ВЗЛОМАТЬ"
	else:
		Sfx.sfx("click")

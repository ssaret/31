extends Control
## Главное меню: уровень, баланс, прогресс, вызов, доход владельца и список игр.

const UI := preload("res://scripts/ui_kit.gd")
const SafeScript := preload("res://scripts/SafeAreaAdapter.gd")
const PortraitScript := preload("res://scripts/portrait.gd")

const CAT_COLORS := {
	"A": Color(0.65, 0.18, 0.18),
	"B": Color(0.12, 0.4, 0.6),
	"C": Color(0.12, 0.45, 0.25),
	"D": Color(0.45, 0.2, 0.6),
}
const CAT_NAMES := {"A": "СЛОТЫ", "B": "БЫСТРЫЕ", "C": "КАРТЫ", "D": "АРКАДА"}

var safe: Control
var bal_label: Label
var lvl_label: Label
var bar: ProgressBar
var bar_label: Label
var income_btn: Button
var mute_btn: Button
var shape_btn: Button
var _fw := 1.0
var _inc_t := 0.0


func _ready() -> void:
	if GameState.pending_story != "":
		get_tree().change_scene_to_file.call_deferred("res://scenes/story.tscn")
		return
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var location_style := int(GameState.lvl()["style"])
	add_child(UI.make_bg(location_style, 4))
	add_child(UI.make_atmosphere(location_style, 4))
	safe = SafeScript.new()
	add_child(safe)
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.add_theme_constant_override("separation", 3)
	safe.add_child(vb)
	var p: Dictionary = GameState.pal()
	# заголовок
	var hm := MarginContainer.new()
	hm.add_to_group("safe_bar")
	vb.add_child(hm)
	var hh := HBoxContainer.new()
	hh.add_theme_constant_override("separation", 6)
	hm.add_child(hh)
	var por: Control = PortraitScript.new()
	por.who = GameState.lvl()["char"]
	por.custom_minimum_size = Vector2(46, 46)
	por.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hh.add_child(por)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 0)
	hh.add_child(tv)
	lvl_label = UI.label("Ур.%d  %s" % [GameState.level, GameState.lvl()["short"]], 13, p["accent"], HORIZONTAL_ALIGNMENT_LEFT)
	tv.add_child(lvl_label)
	if GameState.level == 2:
		lvl_label.material = UI.neon_material()
	bal_label = UI.label("", 20, Color(1, 0.9, 0.4), HORIZONTAL_ALIGNMENT_LEFT)
	bal_label.material = UI.gold_material(0.8)
	tv.add_child(bal_label)
	# прогресс
	var pm := MarginContainer.new()
	pm.add_to_group("safe_bar")
	vb.add_child(pm)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 0)
	pm.add_child(pv)
	bar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 8)
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", UI.box(Color(0, 0, 0, 0.5), 4))
	bar.add_theme_stylebox_override("fill", UI.box(p["accent"], 4))
	pv.add_child(bar)
	bar_label = UI.label("", 10, Color(0.9, 0.9, 0.9))
	pv.add_child(bar_label)
	# инструменты
	var tm := MarginContainer.new()
	tm.add_to_group("safe_bar")
	vb.add_child(tm)
	var tb := HBoxContainer.new()
	tb.add_theme_constant_override("separation", 3)
	tm.add_child(tb)
	mute_btn = UI.button("Звук: вкл", Color(0.25, 0.25, 0.35), 10)
	mute_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mute_btn.custom_minimum_size = Vector2(0, 26)
	mute_btn.pressed.connect(_toggle_mute)
	tb.add_child(mute_btn)
	shape_btn = UI.button("", Color(0.25, 0.25, 0.35), 10)
	shape_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shape_btn.custom_minimum_size = Vector2(0, 26)
	shape_btn.pressed.connect(_toggle_shape)
	tb.add_child(shape_btn)
	if GameState.level in [2, 3] and not GameState.flags.has("duel%d" % GameState.level):
		var db := UI.button("ВЫЗОВ!", Color(0.7, 0.45, 0.05), 10)
		db.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		db.custom_minimum_size = Vector2(0, 26)
		db.pressed.connect(_start_duel)
		tb.add_child(db)
	if GameState.level >= 4:
		income_btn = UI.button("", Color(0.1, 0.45, 0.2), 10)
		income_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		income_btn.custom_minimum_size = Vector2(0, 26)
		income_btn.pressed.connect(_collect)
		tb.add_child(income_btn)
	# список игр
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)
	var sm := MarginContainer.new()
	sm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sm.add_theme_constant_override("margin_left", 4)
	sm.add_theme_constant_override("margin_right", 4)
	sc.add_child(sm)
	var gc := GridContainer.new()
	gc.columns = 2
	gc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gc.add_theme_constant_override("h_separation", 5)
	gc.add_theme_constant_override("v_separation", 5)
	sm.add_child(gc)
	for g in GameState.GAMES:
		gc.add_child(_tile(g))
	GameState.balance_changed.connect(func(_b): _refresh())
	_refresh()


func _tile(g: Dictionary) -> Button:
	var unlocked := GameState.is_unlocked(g)
	var col: Color = CAT_COLORS[g["cat"]]
	var b := UI.button("%s\n%s" % [g["name"], CAT_NAMES[g["cat"]]] if unlocked else "%s\nоткроется: ур.%d" % [g["name"], g["level"]], col, 11)
	b.custom_minimum_size = Vector2(0, 44)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.clip_text = true
	b.disabled = not unlocked
	var scene: String = g["scene"]
	b.pressed.connect(func(): get_tree().change_scene_to_file(scene))
	return b


func _refresh() -> void:
	bal_label.text = GameState.fmt(GameState.balance)
	var nxt := GameState.next_threshold()
	if nxt > 0:
		var cur := int(GameState.lvl()["threshold"])
		bar.value = clampf(float(GameState.balance - cur) / float(nxt - cur) * 100.0, 0.0, 100.0)
		bar_label.text = "до уровня %d: %s / %s" % [GameState.level + 1, GameState.fmt(GameState.balance), GameState.fmt(nxt)]
	else:
		bar.value = 100.0
		bar_label.text = "ВЛАДЕЛЕЦ КАЗИНО. Доход: %s/мин" % GameState.fmt(GameState.INCOME_PER_MIN)
	mute_btn.text = "Звук: выкл" if GameState.muted else "Звук: вкл"
	shape_btn.text = "Экран: круг" if GameState.round_screen else "Экран: квадрат"
	if income_btn:
		income_btn.text = "Касса +%s" % GameState.fmt(GameState.income_pool)


func _toggle_mute() -> void:
	Sfx.set_muted(not GameState.muted)
	GameState.save_game()
	_refresh()


func _toggle_shape() -> void:
	GameState.round_screen = not GameState.round_screen
	GameState.save_game()
	safe.apply()
	_refresh()


func _collect() -> void:
	var got := GameState.collect_income()
	if got > 0:
		Sfx.sfx("coin")
		Fx.burst(income_btn.global_position + income_btn.size * 0.5, Color(1, 0.85, 0.3), 30, 200.0)
		Fx.vibrate(60)
	_refresh()


func _start_duel() -> void:
	GameState.duel_level = GameState.level
	get_tree().change_scene_to_file("res://scenes/story_duel.tscn")


func _process(d: float) -> void:
	if GameState.level >= 4:
		_inc_t += d
		if _inc_t > 0.5:
			_inc_t = 0.0
			_refresh()
		_fw -= d
		if _fw <= 0.0:
			_fw = randf_range(0.8, 2.0)
			var vp := get_viewport_rect().size
			var pos := Vector2(randf_range(vp.x * 0.15, vp.x * 0.85), randf_range(vp.y * 0.05, vp.y * 0.3))
			Fx.burst(pos, Color.from_hsv(randf(), 0.7, 1.0), 36, 160.0, 1.1, 120.0, self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		GameState.save_game()
		get_tree().quit()

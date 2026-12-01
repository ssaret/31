extends "res://scripts/base_game.gd"
## 7. Орёл и Решка: 3D-вращение золотой монеты шейдером перспективы + серия удвоений.

const COIN_SHADER := preload("res://shaders/coin_flip.gdshader")

var coin: ColorRect
var mat: ShaderMaterial
var pot: float = 0.0
var streak := 0
var in_series := false
var pot_label: Label
var cur_face := 0


func _configure() -> void:
	title_text = "Орёл и Решка"


func build_field(f: Control) -> void:
	coin = ColorRect.new()
	coin.set_anchors_preset(Control.PRESET_CENTER)
	coin.offset_left = -52
	coin.offset_right = 52
	coin.offset_top = -40
	coin.offset_bottom = 64
	coin.pivot_offset = Vector2(52, 52)
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat = ShaderMaterial.new()
	mat.shader = COIN_SHADER
	mat.set_shader_parameter("gold_skin", 1.0 if GameState.gold_skin() else 0.0)
	coin.material = mat
	f.add_child(coin)
	pot_label = UI.label("Орёл = звезда, Решка = ромб", 12, Color(1, 0.9, 0.5))
	pot_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	pot_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pot_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	f.add_child(pot_label)
	_idle_buttons()


func _idle_buttons() -> void:
	clear_actions()
	add_action("Орёл", func(): _go(0))
	add_action("Решка", func(): _go(1))
	if in_series:
		add_action("Забрать %s" % GameState.fmt(pot), _cash, Color(0.1, 0.5, 0.2))


func _go(choice: int) -> void:
	if not in_series:
		if not take_bet():
			return
		in_series = true
		pot = bet
		streak = 0
	clear_actions()
	var result := randi() % 2
	await _animate(result)
	if result == choice:
		pot = GameState.money_round(pot * 1.96)
		streak += 1
		toast("Угадал! Банк %s (серия %d)" % [GameState.fmt(pot), streak], Color(0.5, 1, 0.6))
		Sfx.sfx("win")
		Fx.burst(field_center(), Color(1, 0.85, 0.3), 24, 200.0)
		pot_label.text = "Банк: %s  (x1.96 дальше)" % GameState.fmt(pot)
		_idle_buttons()
	else:
		in_series = false
		lose_fx("Не угадал")
		pot_label.text = "Орёл = звезда, Решка = ромб"
		end_round()
		_idle_buttons()


func _cash() -> void:
	if not in_series:
		return
	in_series = false
	pay(pot, "серия %d" % streak)
	pot_label.text = "Орёл = звезда, Решка = ромб"
	end_round()
	_idle_buttons()


func _animate(result: int) -> void:
	var k := randi_range(8, 11)
	var front := result if k % 2 == 0 else 1 - result
	mat.set_shader_parameter("face", float(front))
	Sfx.sfx("flip")
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_method(func(v: float): mat.set_shader_parameter("angle", v), 0.0, float(k) * PI, 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var up := create_tween()
	up.tween_property(coin, "scale", Vector2(1.35, 1.35), 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	up.tween_property(coin, "scale", Vector2(1, 1), 0.7).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	await tw.finished
	mat.set_shader_parameter("angle", 0.0)
	mat.set_shader_parameter("face", float(result))
	cur_face = result
	Fx.vibrate(30)

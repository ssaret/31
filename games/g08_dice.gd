extends "res://scripts/base_game.gd"
## 8. Кости: интерактивный порог (5-95), режим Меньше/Больше, динамический коэффициент.

class Bar extends Control:
	var thr := 50
	var over := false
	var roll := -1

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var x := w * float(thr) / 100.0
		var green := Color(0.15, 0.7, 0.3)
		var red := Color(0.7, 0.15, 0.15)
		if over:
			draw_rect(Rect2(0, 0, x, h), red)
			draw_rect(Rect2(x, 0, w - x, h), green)
		else:
			draw_rect(Rect2(0, 0, x, h), green)
			draw_rect(Rect2(x, 0, w - x, h), red)
		draw_rect(Rect2(x - 2, -3, 4, h + 6), Color(1, 1, 1))
		if roll >= 0:
			var rx := w * float(roll) / 100.0
			draw_colored_polygon(PackedVector2Array([Vector2(rx - 6, -8), Vector2(rx + 6, -8), Vector2(rx, 2)]), Color(1, 0.9, 0.2))
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.6), false, 1.5)

var slider: HSlider
var bar: Control
var res_label: Label
var info: Label
var mode_btn: Button
var over := false


func _configure() -> void:
	title_text = "Кости"


func build_field(f: Control) -> void:
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_top = 18
	vb.add_theme_constant_override("separation", 6)
	f.add_child(vb)
	res_label = UI.label("--", 44, Color(1, 0.9, 0.4))
	res_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(res_label)
	bar = Bar.new()
	bar.custom_minimum_size = Vector2(0, 20)
	vb.add_child(bar)
	slider = HSlider.new()
	slider.min_value = 5
	slider.max_value = 95
	slider.step = 1
	slider.value = 50
	slider.custom_minimum_size = Vector2(0, 26)
	slider.value_changed.connect(func(_v): _update())
	vb.add_child(slider)
	info = UI.label("", 12)
	vb.add_child(info)
	mode_btn = add_action("Меньше", func():
		over = not over
		_update())
	add_action("БРОСИТЬ", _roll, Color(0.1, 0.5, 0.2))
	_update()


func _chance() -> float:
	var t := int(slider.value)
	return float(99 - t) / 100.0 if over else float(t) / 100.0


func _mult() -> float:
	return 0.97 / maxf(0.01, _chance())


func _update() -> void:
	mode_btn.text = "Больше" if over else "Меньше"
	bar.thr = int(slider.value)
	bar.over = over
	bar.queue_redraw()
	info.text = "%s %d  |  шанс %.0f%%  |  x%.2f" % ["Больше" if over else "Меньше", int(slider.value), _chance() * 100.0, _mult()]


func _roll() -> void:
	if busy or not take_bet():
		return
	slider.editable = false
	var t := int(slider.value)
	var r := randi() % 100
	var win := (r > t) if over else (r < t)
	for i in 14:
		res_label.text = "%02d" % (randi() % 100)
		Sfx.sfx("tick")
		await wait(0.05 + float(i) * 0.012)
	res_label.text = "%02d" % r
	bar.roll = r
	bar.queue_redraw()
	slider.editable = true
	if win:
		pay(GameState.money_round(bet * _mult()), "x%.2f" % _mult())
	else:
		lose_fx("Выпало %d" % r)
	end_round()

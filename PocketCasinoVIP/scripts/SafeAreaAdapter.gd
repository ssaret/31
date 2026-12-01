extends Control
## Вписывает игровое поле и панели в круглый/квадратный экран любого размера.
## Для круглых дисплеев: хорды сверху/снизу уже, поэтому панели группы "safe_bar"
## получают боковой отступ ~ 14-17% (хорда окружности на уровне панели).

@export var side_round := 0.07
@export var top_round := 0.11
@export var bottom_round := 0.10
@export var bar_inset_round := 0.17


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	get_viewport().size_changed.connect(apply)
	apply()
	call_deferred("apply")


func apply() -> void:
	var vp := get_viewport_rect().size
	var m := minf(vp.x, vp.y)
	var round_mode: bool = GameState.round_screen
	var side := (vp.x * side_round) if round_mode else 4.0
	var top := (vp.y * top_round) if round_mode else 4.0
	var bot := (vp.y * bottom_round) if round_mode else 4.0
	offset_left = side
	offset_right = -side
	offset_top = top
	offset_bottom = -bot
	var inset := int(vp.x * bar_inset_round) if round_mode else 0
	for n in get_tree().get_nodes_in_group("safe_bar"):
		if n is MarginContainer:
			n.add_theme_constant_override("margin_left", inset)
			n.add_theme_constant_override("margin_right", inset)
	var fs := clampi(int(m / 28.0), 11, 22)
	set_meta("font_size", fs)

extends Control
## Карта, рисуется процедурно. Золотой скин на 4 уровне.

const SymDraw := preload("res://scripts/sym_draw.gd")
const PSEUDO_3D_SHADER := preload("res://shaders/pseudo_3d.gdshader")

var pseudo_material: ShaderMaterial
var rank := 1
var suit := 0
var face_up := true
var gold := false
var held := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	pseudo_material = ShaderMaterial.new()
	pseudo_material.shader = PSEUDO_3D_SHADER
	material = pseudo_material
	resized.connect(_sync_pseudo_3d)


func _ready() -> void:
	_sync_pseudo_3d()


func _sync_pseudo_3d() -> void:
	pivot_offset = size * 0.5
	if pseudo_material:
		pseudo_material.set_shader_parameter("item_size", size)
		pseudo_material.set_shader_parameter("pivot", Vector2(0.5, 0.5))
		pseudo_material.set_shader_parameter("tilt_x", -0.035)
		pseudo_material.set_shader_parameter("tilt_y", 0.025 if held else -0.015)


func setup(r: int, s: int, up: bool = true) -> void:
	rank = r
	suit = s
	face_up = up
	gold = GameState.gold_skin()
	if pseudo_material:
		pseudo_material.set_shader_parameter("gold_shine", 0.48 if gold else 0.0)
		pseudo_material.set_shader_parameter("edge_tint", Color(0.35, 0.22, 0.055, 0.24) if gold else Color(0.12, 0.08, 0.025, 0.20))
	queue_redraw()


func flip_to(up: bool) -> void:
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "scale:x", 0.0, 0.11)
	tw.tween_property(pseudo_material, "shader_parameter/tilt_y", 0.92, 0.11)
	tw.chain().tween_callback(func():
		face_up = up
		queue_redraw())
	tw.chain().tween_property(self, "scale:x", 1.0, 0.14)
	tw.parallel().tween_property(pseudo_material, "shader_parameter/tilt_y", 0.0, 0.14)
	Sfx.sfx("card")


func _draw() -> void:
	var rc := Rect2(Vector2.ZERO, size)
	var radius := int(size.x * 0.12)
	# Объёмная падающая тень и кромка под картой.
	var shadow := StyleBoxFlat.new()
	shadow.bg_color = Color(0.0, 0.0, 0.0, 0.42)
	shadow.set_corner_radius_all(radius)
	draw_style_box(shadow, Rect2(rc.position + Vector2(2.0, 3.0), rc.size))
	if face_up:
		var bgc := Color(0.99, 0.97, 0.9) if not gold else Color(1.0, 0.93, 0.62)
		var bd := Color(0.2, 0.2, 0.2) if not gold else Color(0.85, 0.6, 0.1)
		var sb := StyleBoxFlat.new()
		sb.bg_color = bgc
		sb.border_color = bd
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(radius)
		draw_style_box(sb, rc)
		draw_line(Vector2(5.0, 4.0), Vector2(size.x - 6.0, 4.0), Color(1.0, 1.0, 1.0, 0.56), 1.2, true)
		draw_line(Vector2(size.x - 3.0, 8.0), Vector2(size.x - 3.0, size.y - 8.0), Color(0.0, 0.0, 0.0, 0.14), 1.5, true)
		var red := suit == 1 or suit == 2
		var col := Color(0.85, 0.08, 0.12) if red else Color(0.08, 0.08, 0.12)
		var fs := int(size.x * 0.42)
		draw_string(ThemeDB.fallback_font, Vector2(size.x * 0.1, fs * 0.95), _rank_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		SymDraw.suit(self, suit, Vector2(size.x * 0.28, fs * 1.35), size.x * 0.12, col)
		SymDraw.suit(self, suit, Vector2(size.x * 0.5, size.y * 0.66), size.x * 0.27, col)
		if held:
			var hb := StyleBoxFlat.new()
			hb.bg_color = Color(0, 0, 0, 0)
			hb.border_color = Color(0.2, 1, 0.4)
			hb.set_border_width_all(3)
			hb.set_corner_radius_all(radius)
			draw_style_box(hb, rc)
	else:
		var sb2 := StyleBoxFlat.new()
		sb2.bg_color = Color(0.12, 0.12, 0.35) if not gold else Color(0.15, 0.1, 0.02)
		sb2.border_color = Color(0.95, 0.95, 0.95) if not gold else Color(1, 0.8, 0.2)
		sb2.set_border_width_all(2)
		sb2.set_corner_radius_all(radius)
		draw_style_box(sb2, rc)
		draw_line(Vector2(5.0, 4.0), Vector2(size.x - 6.0, 4.0), Color(1.0, 1.0, 1.0, 0.28), 1.2, true)
		var pc := Color(0.5, 0.5, 1.0, 0.5) if not gold else Color(1, 0.8, 0.2, 0.6)
		var step := size.x * 0.25
		var x := step
		while x < size.x:
			draw_line(Vector2(x, 4), Vector2(x, size.y - 4), pc, 1.0)
			x += step
		var y := step
		while y < size.y:
			draw_line(Vector2(4, y), Vector2(size.x - 4, y), pc, 1.0)
			y += step
		SymDraw.suit(self, 2, size * 0.5, size.x * 0.22, pc)


func _rank_text() -> String:
	return preload("res://scripts/cards.gd").rank_name(rank)

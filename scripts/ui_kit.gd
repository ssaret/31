extends RefCounted
## Статические помощники UI: кнопки, подписи, фон.

const BG_SHADER := preload("res://shaders/bg.gdshader")
const GOLD_SHADER := preload("res://shaders/gold_shine.gdshader")
const NEON_SHADER := preload("res://shaders/neon_glow.gdshader")
const CLUB_ATMOSPHERE := preload("res://scripts/club_atmosphere.gd")


static func pal() -> Dictionary:
	return GameState.pal()


static func money(value: float) -> String:
	## Единый формат денег для интерфейсов и мини-игр.
	return GameState.fmt(value)


static func box(color: Color, radius: int = 10, border: Color = Color(0, 0, 0, 0), bw: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(bw)
	sb.border_color = border
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	return sb


static func button(text: String, color: Color = Color(-1, 0, 0, 1), font: int = 14) -> Button:
	var p := pal()
	var c: Color = p["btn"] if color.r < 0.0 else color
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 32)
	b.add_theme_font_size_override("font_size", font)
	b.add_theme_stylebox_override("normal", box(c, 9, p["accent"], 1))
	b.add_theme_stylebox_override("hover", box(c.lightened(0.15), 9, p["accent"], 1))
	b.add_theme_stylebox_override("pressed", box(c.darkened(0.25), 9, p["accent"], 2))
	b.add_theme_stylebox_override("disabled", box(c.darkened(0.55), 9, Color(0.3, 0.3, 0.3), 1))
	b.add_theme_color_override("font_color", p["text"])
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	b.add_theme_color_override("font_disabled_color", Color(0.6, 0.6, 0.6))
	b.pressed.connect(func(): Sfx.sfx("click"))
	return b


static func label(text: String, size: int = 14, color: Color = Color(-1, 0, 0, 1), align: int = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var p := pal()
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align as HorizontalAlignment
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", p["text"] if color.r < 0.0 else color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func make_bg(style: int, variant: int = 0) -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = BG_SHADER
	m.set_shader_parameter("style", clampi(style, 0, 3))
	m.set_shader_parameter("variant", clampi(variant, 0, 4))
	r.material = m
	return r


static func make_atmosphere(style: int, variant: int = 0) -> Control:
	var atmosphere: Control = CLUB_ATMOSPHERE.new()
	atmosphere.set_anchors_preset(Control.PRESET_FULL_RECT)
	atmosphere.mouse_filter = Control.MOUSE_FILTER_IGNORE
	atmosphere.call("configure", style, variant)
	return atmosphere


static func theme_for_scene(scene_path: String) -> int:
	for game in GameState.GAMES:
		if str(game.get("scene", "")) != scene_path:
			continue
		match str(game.get("cat", "A")):
			"B":
				return 1
			"C":
				return 2
			"D":
				return 3
			_:
				return 0
	return 4


static func gold_material(strength: float = 0.6) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GOLD_SHADER
	m.set_shader_parameter("strength", strength)
	return m


static func neon_material(col: Color = Color(0.2, 0.95, 1.0)) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = NEON_SHADER
	m.set_shader_parameter("glow_color", col)
	return m


static func panel(color: Color = Color(-1, 0, 0, 1)) -> PanelContainer:
	var p := pal()
	var pc := PanelContainer.new()
	var c: Color = p["panel"] if color.r < 0.0 else color
	pc.add_theme_stylebox_override("panel", box(c, 10, p["accent"], 1))
	return pc

extends Node
## «Сок»: частицы, тряска камеры, вибрация, всплывающий текст.

var _tex: GradientTexture2D


func _ready() -> void:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0.0, 1.0])
	_tex = GradientTexture2D.new()
	_tex.gradient = g
	_tex.fill = GradientTexture2D.FILL_RADIAL
	_tex.fill_from = Vector2(0.5, 0.5)
	_tex.fill_to = Vector2(0.5, 0.0)
	_tex.width = 24
	_tex.height = 24


func vibrate(ms: int) -> void:
	if GameState.muted:
		return
	Input.vibrate_handheld(ms)


func shake(cam: Camera2D, amp: float = 8.0, dur: float = 0.5) -> void:
	if cam == null or not is_instance_valid(cam):
		return
	var tw := cam.create_tween()
	var steps := maxi(2, int(dur / 0.03))
	for i in steps:
		var k := 1.0 - float(i) / float(steps)
		tw.tween_property(cam, "offset", Vector2(randf_range(-amp, amp), randf_range(-amp, amp)) * k, 0.03)
	tw.tween_property(cam, "offset", Vector2.ZERO, 0.03)


func burst(pos: Vector2, color: Color = Color(1, 0.85, 0.3), amount: int = 28, speed: float = 220.0, life: float = 0.9, gravity: float = 320.0, parent: Node = null) -> void:
	var host: Node = parent if parent != null else get_tree().current_scene
	if host == null:
		return
	var p := GPUParticles2D.new()
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3(0, -1, 0)
	m.spread = 180.0
	m.initial_velocity_min = speed * 0.4
	m.initial_velocity_max = speed
	m.gravity = Vector3(0, gravity, 0)
	m.scale_min = 0.25
	m.scale_max = 0.7
	m.color = color
	var gr := Gradient.new()
	gr.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	gr.offsets = PackedFloat32Array([0.4, 1.0])
	var gt := GradientTexture1D.new()
	gt.gradient = gr
	m.color_ramp = gt
	p.process_material = m
	p.texture = _tex
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 1.0
	p.local_coords = false
	p.z_index = 100
	host.add_child(p)
	p.global_position = pos
	p.emitting = true
	var t := Timer.new()
	t.wait_time = life + 0.4
	t.one_shot = true
	t.autostart = true
	t.timeout.connect(p.queue_free)
	p.add_child(t)


func rainbow_burst(pos: Vector2, amount: int = 24) -> void:
	var cols := [Color(1, 0.3, 0.3), Color(1, 0.85, 0.2), Color(0.3, 1, 0.5), Color(0.3, 0.8, 1), Color(0.9, 0.4, 1)]
	for c in cols:
		burst(pos, c, amount, 300.0, 1.1)


func float_text(host: Node, pos: Vector2, text: String, color: Color = Color(1, 0.9, 0.4), fsize: int = 18) -> void:
	if host == null:
		return
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.z_index = 120
	host.add_child(l)
	l.global_position = pos - Vector2(l.size.x * 0.5, 0)
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "global_position:y", pos.y - 40, 0.9)
	tw.tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.3)
	tw.chain().tween_callback(l.queue_free)

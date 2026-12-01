extends "res://scripts/base_game.gd"
## 14. Видеопокер (Jacks or Better): тап по карте фиксирует, затем обмен.

const PAYS := {"Роял-флэш": 250, "Стрит-флэш": 50, "Каре": 25, "Фулл-хаус": 9, "Флэш": 6, "Стрит": 4, "Тройка": 3, "Две пары": 2, "Валеты+": 1}

var deck: Array = []
var hand: Array = []
var views: Array = []
var row: Control
var phase := 0
var cw := 52.0
var ch := 74.0
var pt_label: Label


func _configure() -> void:
	title_text = "Видеопокер"


func build_field(f: Control) -> void:
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_top = 16
	f.add_child(vb)
	pt_label = UI.label("Валеты или лучше: x1 | 2 пары x2 | Тройка x3 | Стрит x4 | Флэш x6 | Фулл x9 | Каре x25", 10, Color(0.85, 0.85, 1))
	pt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(pt_label)
	row = Control.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(row)
	_idle()


func _idle() -> void:
	clear_actions()
	add_action("РАЗДАТЬ", _deal, Color(0.1, 0.5, 0.2))


func _deal() -> void:
	if busy or not take_bet():
		return
	for v in views:
		v.queue_free()
	views.clear()
	hand.clear()
	deck = Cards.new_deck()
	for i in 5:
		var c: Vector2i = deck.pop_back()
		hand.append(c)
		var v := make_card(c.x, c.y, true, cw, ch)
		v.gui_input.connect(_on_card_input.bind(i))
		row.add_child(v)
		views.append(v)
	_layout()
	Sfx.sfx("card")
	phase = 1
	clear_actions()
	add_action("ОБМЕН", _draw_phase, Color(0.1, 0.5, 0.2))
	toast("Тапни карты, которые оставить")


func _layout() -> void:
	var avail := row.size.x
	var gap := 4.0
	var total := cw * 5.0 + gap * 4.0
	var s := minf(1.0, avail / total)
	var w := cw * s
	var h := ch * s
	var x0 := (avail - (w * 5.0 + gap * 4.0)) * 0.5
	for i in views.size():
		views[i].size = Vector2(w, h)
		views[i].position = Vector2(x0 + (w + gap) * float(i), maxf(0.0, (row.size.y - h) * 0.5))
		views[i].pivot_offset = views[i].size * 0.5


func _on_card_input(ev: InputEvent, i: int) -> void:
	if phase != 1:
		return
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		views[i].held = not views[i].held
		views[i].queue_redraw()
		Sfx.sfx("click")


func _draw_phase() -> void:
	if phase != 1:
		return
	phase = 2
	clear_actions()
	for i in 5:
		if not views[i].held:
			var c: Vector2i = deck.pop_back()
			hand[i] = c
			views[i].setup(c.x, c.y, true)
			views[i].flip_to(true)
			await wait(0.12)
	await wait(0.4)
	var res := evaluate(hand)
	for v in views:
		v.held = false
		v.queue_redraw()
	if res[1] > 0:
		pay(bet * float(res[1]), str(res[0]))
	else:
		lose_fx("Ничего")
	await wait(1.2)
	phase = 0
	end_round()
	_idle()


static func evaluate(h: Array) -> Array:
	var ranks: Array = []
	var counts := {}
	var suits := {}
	for c in h:
		ranks.append(c.x)
		counts[c.x] = int(counts.get(c.x, 0)) + 1
		suits[c.y] = true
	ranks.sort()
	var flush := suits.size() == 1
	var uniq := counts.size() == 5
	var straight := false
	if uniq:
		if ranks[4] - ranks[0] == 4:
			straight = true
		elif ranks == [1, 10, 11, 12, 13]:
			straight = true
	var royal := ranks == [1, 10, 11, 12, 13]
	var cv: Array = counts.values()
	cv.sort()
	if flush and royal:
		return ["Роял-флэш", 250]
	if flush and straight:
		return ["Стрит-флэш", 50]
	if cv == [1, 4]:
		return ["Каре", 25]
	if cv == [2, 3]:
		return ["Фулл-хаус", 9]
	if flush:
		return ["Флэш", 6]
	if straight:
		return ["Стрит", 4]
	if cv == [1, 1, 3]:
		return ["Тройка", 3]
	if cv == [1, 2, 2]:
		return ["Две пары", 2]
	if cv == [1, 1, 1, 2]:
		for r in counts:
			if counts[r] == 2 and (r == 1 or r >= 11):
				return ["Валеты+", 1]
	return ["Ничего", 0]

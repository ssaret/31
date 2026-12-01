extends Control
## Диалоговые сцены кампании с печатью текста, пропуском и сюжетным выбором.

const UI := preload("res://scripts/ui_kit.gd")
const SafeScript := preload("res://scripts/SafeAreaAdapter.gd")
const PortraitScript := preload("res://scripts/portrait.gd")
const StoryData := preload("res://scripts/story_data.gd")

const NAMES := {
	"jack": "СТАРЫЙ ДЖЕК",
	"violet": "ЛЕДИ ВАЙОЛЕТ",
	"baron": "БАРОН ФОН ГОЛД",
	"hostess": "МИРА · ХОСТЕС",
	"guard": "РЭЙ · ОХРАНА",
	"dealer": "МАРКУС · КРУПЬЕ",
}

var lines: Array = []
var reward: float = 0.0
var idx: int = 0
var typing: bool = false
var portrait: Control
var chapter_lbl: Label
var name_lbl: Label
var text_lbl: Label
var hint_lbl: Label
var safe: Control
var layout: VBoxContainer
var choice_data: Dictionary = {}
var choice_resolved: bool = false
var choice_shown: bool = false
var finished: bool = false
var _tw: Tween
var _choice_box: PanelContainer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# Родительский Control не должен перехватывать касания у дочерних кнопок.
	mouse_filter = Control.MOUSE_FILTER_PASS
	var story_key := GameState.pending_story
	var data: Dictionary = StoryData.STORIES.get(story_key, {})
	if data.is_empty():
		_leave()
		return
	lines = data.get("lines", []).duplicate(true)
	reward = float(data.get("reward", 0.0))
	choice_data = data.get("choice", {})
	var location_style := int(GameState.lvl()["style"])
	add_child(UI.make_bg(location_style, 3))
	add_child(UI.make_atmosphere(location_style, 3))

	# Подложка принимает тап по пустым областям. Контейнеры ниже игнорируют
	# указатель, чтобы событие проходило до неё, а реальные кнопки оставались рабочими.
	var catcher := Control.new()
	catcher.set_anchors_preset(Control.PRESET_FULL_RECT)
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	catcher.gui_input.connect(_on_input)
	add_child(catcher)

	safe = SafeScript.new()
	safe.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(safe)
	layout = VBoxContainer.new()
	layout.set_anchors_preset(Control.PRESET_FULL_RECT)
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_theme_constant_override("separation", 2)
	safe.add_child(layout)

	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_constant_override("separation", 4)
	layout.add_child(header)
	chapter_lbl = UI.label(str(data.get("chapter", "ИСТОРИЯ")), 9, GameState.pal()["accent"], HORIZONTAL_ALIGNMENT_LEFT)
	chapter_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(chapter_lbl)
	var skip_btn := UI.button("ПРОПУСТИТЬ", Color(0.25, 0.25, 0.3), 8)
	skip_btn.custom_minimum_size = Vector2(66, 24)
	skip_btn.pressed.connect(_skip_dialogue)
	header.add_child(skip_btn)

	portrait = PortraitScript.new()
	portrait.size_flags_vertical = Control.SIZE_EXPAND_FILL
	portrait.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	portrait.custom_minimum_size = Vector2(0, 70)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(portrait)
	name_lbl = UI.label("", 12, GameState.pal()["accent"])
	layout.add_child(name_lbl)
	var text_panel := UI.panel()
	text_panel.custom_minimum_size = Vector2(0, 82)
	text_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(text_panel)
	var text_margin := MarginContainer.new()
	text_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_margin.add_theme_constant_override("margin_left", 7)
	text_margin.add_theme_constant_override("margin_right", 7)
	text_margin.add_theme_constant_override("margin_top", 5)
	text_margin.add_theme_constant_override("margin_bottom", 5)
	text_panel.add_child(text_margin)
	text_lbl = UI.label("", 12, GameState.pal()["text"], HORIZONTAL_ALIGNMENT_LEFT)
	text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	text_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_margin.add_child(text_lbl)
	hint_lbl = UI.label("ТАП — ДАЛЬШЕ", 9, Color(0.8, 0.8, 0.8))
	layout.add_child(hint_lbl)

	if lines.is_empty():
		_finish()
		return
	_show(0)


func _show(line_index: int) -> void:
	if line_index < 0 or line_index >= lines.size():
		return
	idx = line_index
	var speaker := "jack"
	var message := ""
	var line = lines[idx]
	if line is Dictionary:
		speaker = str(line.get("who", "jack"))
		message = str(line.get("text", ""))
	elif line is Array and line.size() >= 2:
		speaker = str(line[0])
		message = str(line[1])
	else:
		speaker = "jack"
		message = str(line)

	portrait.who = speaker
	name_lbl.text = NAMES.get(speaker, speaker.to_upper())
	text_lbl.text = message
	text_lbl.visible_ratio = 0.0
	typing = true
	portrait.talking = true
	if _tw and _tw.is_running():
		_tw.kill()
	_tw = create_tween()
	_tw.tween_property(text_lbl, "visible_ratio", 1.0, maxf(0.35, float(message.length()) * 0.025))
	_tw.tween_callback(_typed)
	if idx < lines.size() - 1:
		hint_lbl.text = "ТАП — ДАЛЬШЕ"
	elif not choice_data.is_empty() and not choice_resolved:
		hint_lbl.text = "ТАП — ВЫБРАТЬ"
	else:
		hint_lbl.text = "ТАП — ЗАВЕРШИТЬ"
	Sfx.sfx("tick")


func _typed() -> void:
	typing = false
	portrait.talking = false


func _advance() -> void:
	if finished:
		return
	if typing:
		if _tw and _tw.is_running():
			_tw.kill()
		text_lbl.visible_ratio = 1.0
		_typed()
		return
	if idx + 1 < lines.size():
		_show(idx + 1)
		return
	if not choice_data.is_empty() and not choice_resolved:
		_present_choices()
		return
	_finish()


func _on_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_advance()
	elif event is InputEventScreenTouch and event.pressed:
		_advance()


func _skip_dialogue() -> void:
	if finished or lines.is_empty():
		return
	if typing:
		if _tw and _tw.is_running():
			_tw.kill()
		text_lbl.visible_ratio = 1.0
		_typed()
	elif idx < lines.size() - 1:
		_show(lines.size() - 1)
	elif not choice_data.is_empty() and not choice_resolved:
		_present_choices()
	else:
		_finish()


func _present_choices() -> void:
	if choice_shown or choice_resolved:
		return
	choice_shown = true
	var options: Array = choice_data.get("options", [])
	if options.is_empty():
		choice_resolved = true
		_finish()
		return
	_choice_box = UI.panel()
	_choice_box.mouse_filter = Control.MOUSE_FILTER_STOP
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 3)
	_choice_box.add_child(box)
	var prompt := UI.label(str(choice_data.get("prompt", "ВЫБЕРИ СВОЙ ПУТЬ")), 10, GameState.pal()["accent"])
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(prompt)
	for option_value in options:
		if not (option_value is Dictionary):
			continue
		var option: Dictionary = option_value
		var button := UI.button(str(option.get("label", "ВЫБРАТЬ")), Color(0.28, 0.12, 0.18), 9)
		button.custom_minimum_size = Vector2(0, 30)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_choose.bind(option))
		box.add_child(button)
	layout.add_child(_choice_box)
	hint_lbl.text = "ВЫБЕРИ ДАЛЬНЕЙШИЙ ПУТЬ"


func _choose(option: Dictionary) -> void:
	if finished or choice_resolved:
		return
	choice_resolved = true
	var flag_name := str(option.get("flag", ""))
	if not flag_name.is_empty():
		GameState.flags[flag_name] = option.get("value", "")
	reward += maxf(0.0, float(option.get("reward", 0.0)))
	var epilogue: Array = option.get("lines", [])
	if _choice_box:
		_choice_box.queue_free()
		_choice_box = null
	choice_shown = false
	if epilogue.is_empty():
		_finish()
		return
	var first_epilogue_line := lines.size()
	lines.append_array(epilogue.duplicate(true))
	_show(first_epilogue_line)
	Sfx.sfx("bigwin")
	Fx.vibrate(80)


func _finish() -> void:
	if finished:
		return
	finished = true
	var key := GameState.pending_story
	GameState.pending_story = ""
	if key == "level4":
		GameState.flags["campaign_complete"] = true
	if reward > 0.0:
		GameState.add_balance(reward)
		Sfx.sfx("bigwin")
		Fx.vibrate(150)
	if key == "level4":
		Sfx.sfx("jackpot")
	GameState.save_game()
	_leave()


func _leave() -> void:
	get_tree().change_scene_to_file.call_deferred("res://scenes/main_menu.tscn")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if not choice_data.is_empty() and not choice_resolved:
			if idx < lines.size() - 1:
				_show(lines.size() - 1)
			else:
				_present_choices()
		else:
			_finish()

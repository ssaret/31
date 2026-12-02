extends SceneTree
## CI-прогон: открывает каждую игру, жмёт все кнопки действий, ловит ошибки в логе движка.
## Маркеры идут в stderr, чтобы порядок совпадал с ошибками Godot.

func _initialize() -> void:
	call_deferred("_run")

func _wait(sec: float) -> void:
	await create_timer(sec).timeout

func _run() -> void:
	Engine.time_scale = 4.0
	await process_frame
	var gs: Node = root.get_node("GameState")
	var only := OS.get_environment("SMOKE_ONLY")
	await _check_menu_and_progress(gs)
	for g in gs.GAMES:
		if only != "" and str(g["id"]) != only:
			continue
		gs.balance = 1.0e9
		printerr("SMOKE_BEGIN %s %s" % [g["id"], g["scene"]])
		var ps = load(str(g["scene"]))
		if ps == null:
			printerr("SMOKE_FAIL %s load" % g["id"])
			continue
		var inst: Node = ps.instantiate()
		root.add_child(inst)
		for i in 4:
			await process_frame
		printerr("SMOKE_BUTTONS %s n=%d" % [g["id"], _buttons(inst).size()])
		var presses := 0
		for round_i in 4:
			var waited := 0.0
			var ready_btns: Array = _ready_buttons(inst)
			while ready_btns.is_empty() and waited < 25.0:
				await _wait(0.5)
				waited += 0.5
				ready_btns = _ready_buttons(inst)
			if ready_btns.is_empty():
				printerr("SMOKE_STUCK %s round=%d no enabled button after %.0fs" % [g["id"], round_i, waited])
				break
			for b in ready_btns:
				if is_instance_valid(b) and not b.disabled:
					printerr("SMOKE_PRESS %s '%s'" % [g["id"], b.text])
					b.pressed.emit()
					presses += 1
					await _wait(0.3)
			await _wait(0.5)
		printerr("SMOKE_PRESSES %s %d" % [g["id"], presses])
		if is_instance_valid(inst):
			inst.queue_free()
		await process_frame
		printerr("SMOKE_END %s" % g["id"])
	printerr("SMOKE_DONE")
	quit(0)


func _buttons(inst: Node) -> Array:
	var out: Array = []
	if is_instance_valid(inst) and "action_row" in inst and inst.action_row != null:
		for c in inst.action_row.get_children():
			if c is Button:
				out.append(c)
	return out

func _ready_buttons(inst: Node) -> Array:
	var out: Array = []
	for b in _buttons(inst):
		if not b.disabled and b.visible:
			out.append(b)
	if is_instance_valid(inst) and "door_buttons" in inst:
		for b in inst.door_buttons:
			if is_instance_valid(b) and not b.disabled and b.visible:
				out.append(b)
	return out


func _check_menu_and_progress(gs: Node) -> void:
	printerr("SMOKE_BEGIN menu res://scenes/main_menu.tscn")
	gs.balance = 500.0
	gs.level = 1
	var menu: Node = load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	for i in 4:
		await process_frame
	gs.add_balance(2000000.0)  # проходит все уровни сразу
	await _wait(0.5)
	printerr("SMOKE_LEVEL %d campaign=%s pending=%s" % [gs.level, str(gs.flags.get("campaign_complete", false)), str(gs.levelup_pending)])
	menu.queue_free()
	await process_frame
	printerr("SMOKE_BEGIN rescue res://games/g07_coinflip.tscn")
	gs.level = 1
	gs.balance = 0.0
	var g: Node = load("res://games/g07_coinflip.tscn").instantiate()
	root.add_child(g)
	for i in 4:
		await process_frame
	gs.balance = 0.0
	g._check_progress()
	await _wait(0.5)
	printerr("SMOKE_RESCUE balance=%s" % str(gs.balance))
	g.queue_free()
	await process_frame

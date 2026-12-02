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
		var btns: Array = []
		if "action_row" in inst and inst.action_row != null:
			for c in inst.action_row.get_children():
				if c is Button:
					btns.append(c)
		printerr("SMOKE_BUTTONS %s n=%d" % [g["id"], btns.size()])
		for round_i in 3:
			for b in btns:
				if is_instance_valid(b) and not b.disabled and b.visible:
					printerr("SMOKE_PRESS %s '%s'" % [g["id"], b.text])
					b.pressed.emit()
					await _wait(0.5)
			await _wait(1.0)
		if is_instance_valid(inst):
			inst.queue_free()
		await process_frame
		printerr("SMOKE_END %s" % g["id"])
	printerr("SMOKE_DONE")
	quit(0)

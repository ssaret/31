extends "res://scripts/slot_base.gd"
## CASCADE 6: сетка 6x5, кластеры 5+, взрывы, падения, растущий каскадный множитель.

var free_spins_left := 0


func _configure() -> void:
	title_text = "CASCADE 6"
	slot_id = "cascade_six"
	cols = 6
	rows = 5
	wild_id = "wild"
	scatter_id = "scatter"
	sym_ids = ["gem_r", "gem_g", "gem_b", "gem_y", "gem_p", "wild", "scatter"]
	sym_w = [10, 10, 10, 10, 10, 2, 1]
	paytable = {}
	bonus_buy_cost = 95.0


func _cluster_payout(size: int) -> float:
	if size < 5:
		return 0.0
	if size <= 6:
		return 0.22 + float(size - 5) * 0.12
	if size <= 9:
		return 0.46 + float(size - 7) * 0.17
	return 0.97 + float(size - 10) * 0.22


func _find_clusters() -> Array:
	var visited := {}
	var clusters: Array = []
	for column_index in range(cols):
		for row_index in range(rows):
			var start := Vector2i(column_index, row_index)
			if visited.has(start):
				continue
			var root_symbol := str(grid[column_index][row_index])
			if root_symbol == scatter_id:
				visited[start] = true
				continue
			var match_symbol := root_symbol
			if root_symbol == wild_id:
				for direction in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var candidate: Vector2i = start + direction
					if candidate.x >= 0 and candidate.x < cols and candidate.y >= 0 and candidate.y < rows:
						var candidate_symbol := str(grid[candidate.x][candidate.y])
						if candidate_symbol != wild_id and candidate_symbol != scatter_id:
							match_symbol = candidate_symbol
							break
			var component: Array = []
			var queue: Array = [start]
			visited[start] = true
			while not queue.is_empty():
				var point: Vector2i = queue.pop_front()
				component.append(point)
				for direction in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var next_point: Vector2i = point + direction
					if next_point.x < 0 or next_point.x >= cols or next_point.y < 0 or next_point.y >= rows:
						continue
					if visited.has(next_point):
						continue
					var next_symbol := str(grid[next_point.x][next_point.y])
					if next_symbol == scatter_id:
						continue
					if next_symbol == match_symbol or next_symbol == wild_id:
						visited[next_point] = true
						queue.append(next_point)
			if component.size() >= 5:
				clusters.append(component)
	return clusters


func _collapse_grid(removed: Dictionary) -> void:
	for column_index in range(cols):
		var survivors: Array = []
		for row_index in range(rows):
			var point := Vector2i(column_index, row_index)
			if not removed.has(point):
				survivors.append(str(grid[column_index][row_index]))
		while survivors.size() < rows:
			survivors.push_front(pick_symbol())
		grid[column_index] = survivors


func _run_cascade_round(free_mode: bool) -> float:
	grid = gen_grid()
	await animate(grid)
	var total := 0.0
	var cascade_index := 0
	while cascade_index < clampi(4 + _rank_level, 5, 10):
		var clusters: Array = _find_clusters()
		if clusters.is_empty():
			break
		var removed := {}
		var cluster_gain := 0.0
		for component in clusters:
			cluster_gain += _cluster_payout(component.size())
			for point in component:
				removed[point] = true
				var color := Color(0.35, 0.9, 1.0)
				Fx.burst(reels[point.x].global_position + Vector2(reels[point.x].size.x * 0.5, (float(point.y) + 0.5) * reels[point.x].size.y / float(rows)), color, 8, 100.0, 0.35)
		var cascade_multiplier := 1.0 + float(cascade_index) * 0.5
		if free_mode:
			cascade_multiplier += 0.75
		total += cluster_gain * cascade_multiplier
		toast("TUMBLE %d · x%.1f" % [cascade_index + 1, cascade_multiplier], Color(0.5, 1, 0.9))
		Sfx.sfx("explode")
		Fx.vibrate(30 + cascade_index * 8)
		await wait(0.28)
		_collapse_grid(removed)
		await animate(grid)
		cascade_index += 1
	return total


func do_spin() -> void:
	var scatter_before := 0
	var total_multiplier := 0.0
	grid = gen_grid()
	await animate(grid)
	scatter_before = scatter_count()
	# Первый набор уже остановлен; каскадный проход продолжает с выпавшего поля.
	var cascade_gain := await _resolve_from_current_grid(false)
	total_multiplier += cascade_gain
	if scatter_before >= 3:
		var bonus_count := 6 + _rank_level
		free_spins_left = bonus_count
		toast("SCATTER BONUS · %d КРУТКИ" % bonus_count, Color(1, 0.85, 0.25))
		while free_spins_left > 0:
			free_spins_left -= 1
			total_multiplier += await _run_cascade_round(true)
			if scatter_count() >= 3 and free_spins_left < 18:
				free_spins_left = mini(18, free_spins_left + 2)
				toast("SCATTER RETRIGGER · +2", Color(1, 0.85, 0.25))
	if total_multiplier > 0.0:
		pay(maxf(1.0, GameState.money_round(bet * total_multiplier)), "CASCADE x%.2f" % total_multiplier)
	else:
		lose_fx("Кластеры не собрались")


func _resolve_from_current_grid(free_mode: bool) -> float:
	var total := 0.0
	var index := 0
	while index < clampi(4 + _rank_level, 5, 10):
		var clusters: Array = _find_clusters()
		if clusters.is_empty():
			break
		var removed := {}
		var gain := 0.0
		for component in clusters:
			gain += _cluster_payout(component.size())
			for point in component:
				removed[point] = true
				var particle_position: Vector2 = reels[point.x].global_position + Vector2(reels[point.x].size.x * 0.5, (float(point.y) + 0.5) * reels[point.x].size.y / float(rows))
				Fx.burst(particle_position, Color(0.35, 0.9, 1.0), 7, 115.0, 0.3)
				reels[point.x].flash([point.y])
		var mult := 1.0 + float(index) * 0.5 + (0.5 if free_mode else 0.0)
		total += gain * mult
		toast("КАСКАД %d · x%.1f" % [index + 1, mult], Color(0.5, 1, 0.9))
		Sfx.sfx("explode")
		await wait(0.28)
		_collapse_grid(removed)
		await animate(grid)
		index += 1
	return total


func run_bonus_buy() -> void:
	var total_multiplier := 0.0
	var spins := 10 + _rank_level
	toast("КУПЛЕН БОНУС · %d КАСКАДНЫХ РАУНДОВ" % spins, Color(1, 0.85, 0.25))
	for _spin_index in range(spins):
		total_multiplier += await _run_cascade_round(true)
	if total_multiplier > 0.0:
		pay(maxf(1.0, GameState.money_round(bet * total_multiplier)), "SUPER TUMBLE x%.2f" % total_multiplier)
	else:
		lose_fx("Бонус без кластеров")

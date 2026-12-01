extends SceneTree
## Headless CI validator: loads every project script, scene and shader through Godot's resource loader.

var errors: Array[String] = []
var checked_scripts := 0
var checked_scenes := 0
var checked_shaders := 0

func _initialize() -> void:
	call_deferred("_validate_project")

func _validate_project() -> void:
	_validate_directory("res://scripts", [".gd"])
	_validate_directory("res://games", [".gd", ".tscn"])
	_validate_directory("res://scenes", [".tscn"])
	_validate_directory("res://shaders", [".gdshader"])
	_validate_catalog_source()
	if errors.is_empty():
		print("RESOURCE_VALIDATION_OK scripts=%d scenes=%d shaders=%d games=52" % [checked_scripts, checked_scenes, checked_shaders])
		quit(0)
	else:
		for message in errors:
			printerr(message)
		printerr("RESOURCE_VALIDATION_FAILED errors=%d" % errors.size())
		quit(1)

func _validate_directory(path: String, extensions: Array[String]) -> void:
	var directory := DirAccess.open(path)
	if directory == null:
		errors.append("Cannot open directory: %s" % path)
		return
	directory.list_dir_begin()
	var filename := directory.get_next()
	while not filename.is_empty():
		if not directory.current_is_dir():
			var matches := false
			for extension in extensions:
				if filename.ends_with(extension):
					matches = true
					break
			if matches:
				var resource_path := path.path_join(filename)
				var resource := ResourceLoader.load(resource_path)
				if resource == null:
					errors.append("Failed to load resource: %s" % resource_path)
				elif filename.ends_with(".gd"):
					checked_scripts += 1
				elif filename.ends_with(".tscn"):
					checked_scenes += 1
				elif filename.ends_with(".gdshader"):
					checked_shaders += 1
		filename = directory.get_next()
	directory.list_dir_end()

func _validate_catalog_source() -> void:
	var catalog_source := FileAccess.get_file_as_string("res://scripts/GameState.gd")
	if catalog_source.is_empty():
		errors.append("Cannot read GameState.gd")
		return
	for index in range(1, 53):
		var game_id := "g%02d" % index
		var id_token := '"id": "%s"' % game_id
		if catalog_source.count(id_token) != 1:
			errors.append("Expected exactly one catalog entry for %s" % game_id)
	var active_scene_paths := [
		"res://games/g01_megaways.tscn", "res://games/g02_cascade6.tscn", "res://games/g03_holdwin.tscn", "res://games/g04_book_slots.tscn",
		"res://games/g05_tower.tscn", "res://games/g06_limbo.tscn", "res://games/g07_coinflip.tscn", "res://games/g08_dice.tscn",
		"res://games/g09_mines.tscn", "res://games/g10_crash.tscn", "res://games/g11_wheel.tscn", "res://games/g12_shell.tscn",
		"res://games/g13_blackjack.tscn", "res://games/g14_poker.tscn", "res://games/g15_baccarat.tscn", "res://games/g16_hilo.tscn",
		"res://games/g17_roulette.tscn", "res://games/g18_plinko.tscn", "res://games/g19_keno.tscn", "res://games/g20_darts.tscn",
		"res://games/g21_vault.tscn", "res://games/g22_derby.tscn", "res://games/g23_aviator.tscn", "res://games/g24_sicbo.tscn",
		"res://games/g25_scratch.tscn", "res://games/g26_penalty.tscn", "res://games/g27_blackjack_pro.tscn", "res://games/g28_holdem.tscn",
		"res://games/g29_war.tscn", "res://games/g30_reddog.tscn", "res://games/g31_wheel_fortune.tscn", "res://games/g32_stairs.tscn",
		"res://games/g33_coin_stairs.tscn", "res://games/g34_lottery.tscn", "res://games/g35_pachinko.tscn", "res://games/g36_aviator_dice.tscn",
		"res://games/g37_diamonds.tscn", "res://games/g38_rps.tscn", "res://games/g39_russian_roulette.tscn", "res://games/g40_goal.tscn",
		"res://games/g41_balloon.tscn", "res://games/g42_fishing.tscn", "res://games/g43_andar_bahar.tscn", "res://games/g44_dragon_tiger.tscn",
		"res://games/g45_cockfight.tscn", "res://games/g46_mega_ball.tscn", "res://games/g47_wild_jackpot.tscn", "res://games/g48_super_scatter.tscn",
		"res://games/g49_ancient_gods.tscn", "res://games/g50_mega_money.tscn", "res://games/g51_neon_respin.tscn", "res://games/g52_jackpot_cascade.tscn"
	]
	for scene_path in active_scene_paths:
		if not ResourceLoader.exists(scene_path):
			errors.append("Missing game scene: %s" % scene_path)
		if not catalog_source.contains(scene_path):
			errors.append("Game scene not registered in catalog: %s" % scene_path)
	if active_scene_paths.size() != 52:
		errors.append("Internal validator catalog size is not 52")

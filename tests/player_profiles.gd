extends SceneTree

var failures := 0
var checks := 0

func check(passed: bool, label: String) -> void:
	checks += 1
	if not passed:
		failures += 1
		printerr(label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var script = load("res://scripts/player_profiles.gd")
	check(script != null, "Local player profiles are available")
	if script:
		var store = script.new()
		store.directory = OS.get_temp_dir().path_join("kumite-test-%s" % Crypto.new().generate_random_bytes(8).hex_encode())
		store.load_profiles()
		var ana: String = store.create_profile("  Ana  ")
		var ben: String = store.create_profile("Ben")
		check(ana.length() == 32 and ben != ana, "Players have independent portable identities")
		check(store.create_profile("ANA") == "" and store.create_profile("  ") == "", "Duplicate and empty names are rejected")
		check(store.set_style(ana, "Thailand") and store.set_record(ana, "plates", 200), "Style and record can be saved")
		var backup: String = store.export_profile(ana)
		store.set_record(ana, "plates", 230)
		check(store.import_profile(backup) == ana and store.players[ana].records.plates == 230, "Importing an old backup preserves newer progress")
		check(store.players[ben].records.is_empty() and store.players[ben].style == "Japan", "Other profiles keep their own data")
		var copy = script.new()
		copy.directory = store.directory.path_join("another-device")
		copy.load_profiles()
		check(copy.import_profile(backup) == ana and copy.export_profile(ana) == backup, "Portable file round-trips on a fresh device")
		check(copy.import_profile("{broken") == "" and copy.import_profile(backup.replace(ana, "../invalid")) == "", "Malformed backups are refused")
		var invalid: Dictionary = JSON.parse_string(backup)
		invalid.version = 2
		check(copy.import_profile(JSON.stringify(invalid)) == "", "A newer file format cannot overwrite an existing profile")
		invalid.version = 1
		invalid.records.plates = -3
		check(copy.import_profile(JSON.stringify(invalid)) == "" and copy.export_profile(ana) == backup, "Invalid records leave the original intact")
		var another: Dictionary = JSON.parse_string(backup)
		another.id = ben
		check(copy.import_profile(JSON.stringify(another)) == ben and copy.players[ben].name == "Ana (2)", "An unrelated namesake gets an independent profile")
		copy = script.new()
		copy.directory = store.directory
		copy.load_profiles()
		check(copy.players.size() == 2 and copy.players[ana].records.plates == 230, "Profiles survive a restart")
		await check_game_profiles(store.directory, ana, ben)
		await check_legacy_records(store.directory.path_join("legacy"))
		for dir: String in [store.directory.path_join("another-device"), store.directory.path_join("legacy"), store.directory]:
			for file in DirAccess.get_files_at(dir):
				DirAccess.remove_absolute(dir.path_join(file))
			DirAccess.remove_absolute(dir)
	print("PROFILE checks=%d failures=%d" % [checks, failures])
	quit(int(failures > 0))

func check_game_profiles(directory: String, ana: String, ben: String) -> void:
	var scene = load("res://main.tscn")
	var game = scene.instantiate()
	game.profiles.directory = directory
	game.title_settings_path = directory.path_join("settings.cfg")
	game.language_settings_path = directory.path_join("language.cfg")
	game.survival.record_path = directory.path_join("old-times.cfg")
	root.add_child(game)
	game.set_physics_process(false)
	for locale in ["de", "en"]:
		var before := 230 if locale == "de" else 300
		var after := 300 if locale == "de" else 400
		TranslationServer.set_locale(locale)
		game.show_menu()
		game.menu_buttons[game.MenuItem.PROFILES].pressed.emit()
		check(game.phase == "player_profiles" and game.profile_menu.export_button.disabled, "Guests cannot export a profile")
		check(root.content_scale_mode == Window.CONTENT_SCALE_MODE_CANVAS_ITEMS, "Profiles use the HD title menu renderer")
		for button in game.interface.find_children("*", "Button", false, false):
			check(button.get_theme_stylebox("focus") is StyleBoxTexture, "Profile controls use the title brush to show focus")
		check(game.profile_menu.selector.has_focus(), "Profiles opens with the selector focused")
		check(game.profile_menu.export_button.focus_mode == Control.FOCUS_NONE, "Disabled export cannot take focus from other actions")
		game.profile_menu.choose(ana)
		check(game.survival.best_time(2) == before and game.player_styles[0] == "Thailand", "Training and style use the selected profile")
		game.survival.start(2)
		game.survival.ticks = after
		game.survival.end_run()
		check(game.survival.best_time(2) == after, "The training result persists to the selected profile")
		game.profile_menu.choose_file(true)
		var dialog: FileDialog = game.interface.get_child(-1)
		check(dialog.visible and dialog.current_file == "Kumite-Ana.json", "Native export suggests the selected player's filename")
		var backup := directory.path_join("test-backup.txt")
		dialog.file_selected.emit(backup)
		dialog.hide()
		game.profile_menu.choose(ben)
		check(game.survival.best_time(2) == 0, "Training changes owner when the profile changes")
		game.profile_menu.choose_file(false)
		dialog = game.interface.get_child(-1)
		dialog.file_selected.emit(backup)
		dialog.hide()
		check(game.profile_ids[0] == ana and game.survival.best_time(2) == after, "Import restores the active profile and records")
		game.profile_menu.close()
		game.show_tournament_setup()
		game.setup_options.assign([Vector2i(1, 2)])
		game.setup_index = 0
		game.show_fighter_selection()
		game.overlay_buttons[3].pressed.emit()
		game.profile_menu.cycle(1)
		check(game.profile_ids == [ana, ben, ""], "Second seat skips player one's profile")
		game.profile_menu.receive_backup(FileAccess.get_file_as_string(backup))
		check(game.profile_ids == [ana, ben, ""], "Importing a seated player's backup keeps both assignments")
		game.profile_menu.close()
		check(game.phase == "fighter_menu" and game.overlay_buttons[3].has_focus(), "Back returns to the correct fighter")
		game.profile_menu.open(1, "fighter_menu")
		game.profile_menu.choose("")
		game.profile_menu.close()
		game.profile_menu.open(0, "menu")
		game.profile_menu.choose("")
		game.survival.start(2)
		game.survival.ticks = 700
		game.survival.end_run()
		check(game.survival.best_time(2) == 0 and not game.survival.record, "Guests cannot alter anyone's best times")
		game.profile_menu.close()
	game.select_player_profile(0, ana)
	game.select_player_profile(1, ben)
	game.music.stop()
	game.queue_free()
	await process_frame
	game = scene.instantiate()
	game.profiles.directory = directory
	game.title_settings_path = directory.path_join("settings.cfg")
	game.language_settings_path = directory.path_join("language.cfg")
	root.add_child(game)
	check(game.profile_ids == [ana, ben, ""] and game.survival.best_time(2) == 400, "A new game restores the original seats and records")
	game.music.stop()
	game.queue_free()
	await create_timer(0.2).timeout

func check_legacy_records(directory: String) -> void:
	DirAccess.make_dir_recursive_absolute(directory)
	var old := ConfigFile.new()
	old.set_value("times", "arrows", 700)
	old.save(directory.path_join("old-times.cfg"))
	for launch in 2:
		var game = load("res://main.tscn").instantiate()
		game.profiles.directory = directory
		game.title_settings_path = directory.path_join("settings.cfg")
		game.language_settings_path = directory.path_join("language.cfg")
		game.survival.record_path = directory.path_join("old-times.cfg")
		root.add_child(game)
		check(game.profiles.players.size() == 1 and game.survival.best_time(1) == 700,
			"Earlier anonymous records remain available in one profile on launch %d" % launch)
		game.music.stop()
		game.queue_free()
		await create_timer(0.2).timeout

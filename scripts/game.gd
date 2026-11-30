extends Node2D

const Tournament = preload("res://scripts/tournament.gd")
const BonusRound = preload("res://scripts/bonus_round.gd")
const Training = preload("res://scripts/training.gd")
const Survival = preload("res://scripts/survival.gd")
const Campaign = preload("res://scripts/campaign.gd")
const Fighter = preload("res://scripts/fighter.gd")
const LocalInput = preload("res://scripts/local_input.gd")
const ArenaView = preload("res://scripts/arena_view.gd")
const FighterArt = preload("res://scripts/fighter_art.gd")
const MONO_FONT = preload("res://assets/IBMPlexMono-Medium.ttf")
const FIGHT_CUE_FRAMES := 25
const DEFAULT_LOCALE := "en"
const LANGUAGE_SETTINGS_PATH := "user://language.cfg"
const TITLE_SETTINGS_PATH := "user://settings.cfg"
const DEFAULT_MUSIC_VOLUME := 50
const MUSIC_BUS := &"Music"
const VOICE_BUS := &"Voice"
const ANNOUNCEMENT_LEVEL_KEYS := ["SETTINGS_OFF", "SETTINGS_REFEREE", "SETTINGS_HIGHLIGHTS", "SETTINGS_ALL"]

enum TitleItem { PLAY, SETTINGS, CREDITS }
enum SettingsItem { SOUND, ANNOUNCEMENTS, DISPLAY, LANGUAGE, CONTROLS, BACK }
enum AnnouncementLevel { OFF, REFEREE, HIGHLIGHTS, ALL }
enum MenuItem { FIGHTERS, TOURNAMENT, TRAINING, TESTS, QUIT }

var tournament := Tournament.new()
var bonus := BonusRound.new()
var training := Training.new()
var survival := Survival.new()
var campaign := Campaign.new()
var training_command := Vector3i.ZERO
var controls := LocalInput.new()
var phase := "menu"
var view: Node2D
var interface: Control
var menu_buttons: Array[Button] = []
var overlay_buttons: Array[Button] = []
var pads: Array[int] = []
var tournament_seats: Array[int] = []
var setup_options: Array[Vector2i] = []
var setup_index := 0
var setup_button: Button
var player_styles: Array[String] = ["Japan", "Japan", "Japan"]
var style_buttons: Array[Button] = []
var choosing_for_tournament := false
var solo_duel := false
var preferred_pad := -1
var menu_axis: Dictionary = {}
var pending_turns: Dictionary = {}
var practice_cpu := false
var paused_from := "fight"
var help_from := "menu"
var banner := 0
var message := ""
var result_delay := 0
var hit_sound: AudioStreamPlayer
var tick_sound: AudioStreamPlayer
var music := AudioStreamPlayer.new()
var announcer := preload("res://scripts/fight_announcer.gd").new()
var language_settings_path := LANGUAGE_SETTINGS_PATH
var title_settings := ConfigFile.new()
var title_settings_path := TITLE_SETTINGS_PATH
var music_volume := DEFAULT_MUSIC_VOLUME
var announcement_level: int = AnnouncementLevel.ALL
var volume_slider: HSlider
var settings_focus: Array[Control] = []

func _ready() -> void:
	load_language()
	load_title_settings()
	view = ArenaView.new()
	view.game = self
	add_child(view)
	interface = Control.new()
	interface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	interface.size = Vector2(640, 360)
	add_child(interface)
	hit_sound = make_sound(false)
	hit_sound.max_polyphony = 3
	tick_sound = make_sound(true)
	music.name = "Music"
	music.bus = MUSIC_BUS
	add_child(music)
	announcer.bus = VOICE_BUS
	add_child(announcer)
	survival.load_records()
	Input.joy_connection_changed.connect(on_pad_connection)
	get_window().focus_exited.connect(on_focus_lost)
	show_title()

func show_title(focus_index: int = TitleItem.PLAY) -> void:
	open_submenu("title")
	for label in ["MENU_PLAY", "MENU_SETTINGS", "MENU_CREDITS"]:
		var index := overlay_buttons.size()
		var button := add_button(tr(label), Vector2(35, 203 + index * 35), Vector2(151, 28))
		button.add_theme_font_size_override("font_size", 12)
		button.add_theme_stylebox_override("normal", button_style(
			Color("9e2b20") if index == TitleItem.PLAY else Color("111b24"), Color("86574c")))
		button.add_theme_stylebox_override("hover", button_style(Color("462f30"), Color("dc9a72")))
		overlay_buttons.append(button)
	overlay_buttons[TitleItem.PLAY].pressed.connect(show_menu)
	overlay_buttons[TitleItem.SETTINGS].pressed.connect(show_settings)
	overlay_buttons[TitleItem.CREDITS].pressed.connect(show_credits)
	set_neighbors(overlay_buttons)
	overlay_buttons[focus_index].grab_focus()

func show_settings(focus_index: int = SettingsItem.SOUND) -> void:
	open_submenu("settings")
	var sound := tr("SETTINGS_OFF") if AudioServer.is_bus_mute(0) else tr("SETTINGS_ON")
	var display := tr("SETTINGS_FULLSCREEN") if is_fullscreen() else tr("SETTINGS_WINDOWED")
	submenu_button(tr("SETTINGS_SOUND") % sound, 179, toggle_sound)
	volume_slider = HSlider.new()
	volume_slider.name = "MusicVolume"
	volume_slider.position = Vector2(130, 203)
	volume_slider.size = Vector2(109, 22)
	volume_slider.max_value = 100.0
	volume_slider.step = 1.0
	volume_slider.set_value_no_signal(music_volume)
	volume_slider.accessibility_name = tr("SETTINGS_VOLUME")
	volume_slider.value_changed.connect(set_music_volume)
	interface.add_child(volume_slider)
	submenu_button(announcement_setting_text(), 225, change_announcement_level.bind(1))
	submenu_button(tr("SETTINGS_DISPLAY") % display, 250, toggle_fullscreen)
	submenu_button(tr("MENU_LANGUAGE"), 275, show_language_menu)
	submenu_button(tr("MENU_CONTROLS"), 300, show_help)
	submenu_button(tr("NAV_BACK"), 325, show_title.bind(TitleItem.SETTINGS))
	for button in overlay_buttons:
		button.size.y = 22.0
	settings_focus.assign(overlay_buttons)
	settings_focus.insert(SettingsItem.SOUND + 1, volume_slider)
	set_neighbors(settings_focus)
	overlay_buttons[focus_index].grab_focus()

func show_credits() -> void:
	open_submenu("credits")
	submenu_button(tr("NAV_BACK"), 303, show_title.bind(TitleItem.CREDITS))
	finish_submenu()

func load_title_settings() -> void:
	title_settings.load(title_settings_path)
	var saved_level: Variant = title_settings.get_value("audio", "announcement_level", AnnouncementLevel.ALL)
	if saved_level is int and saved_level >= AnnouncementLevel.OFF and saved_level <= AnnouncementLevel.ALL:
		announcement_level = saved_level
	var saved_volume: Variant = title_settings.get_value("audio", "volume", DEFAULT_MUSIC_VOLUME)
	if saved_volume is int:
		music_volume = clampi(saved_volume, 0, 100)
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(MUSIC_BUS), music_volume / 100.0)
	var muted: Variant = title_settings.get_value("audio", "muted", false)
	AudioServer.set_bus_mute(0, muted is bool and muted)
	var fullscreen: Variant = title_settings.get_value("display", "fullscreen", is_fullscreen())
	if fullscreen is bool and fullscreen != is_fullscreen():
		get_window().mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED

func set_music_volume(value: float) -> void:
	music_volume = roundi(value)
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(MUSIC_BUS), music_volume / 100.0)
	save_title_setting("audio", "volume", music_volume)

func announcement_setting_text() -> String:
	return tr("SETTINGS_ANNOUNCEMENTS") % tr(ANNOUNCEMENT_LEVEL_KEYS[announcement_level])

func change_announcement_level(offset: int) -> void:
	announcement_level = posmod(announcement_level + offset, ANNOUNCEMENT_LEVEL_KEYS.size())
	overlay_buttons[SettingsItem.ANNOUNCEMENTS].text = announcement_setting_text()
	save_title_setting("audio", "announcement_level", announcement_level)

func play_music(track: AudioStreamMP3) -> void:
	if music.stream == track and music.playing:
		return
	music.stream = track
	music.play()

func play_arena_music() -> void:
	var location := campaign.location if campaign.active else 0
	play_music(Campaign.LOCATIONS[location].music)

func toggle_sound() -> void:
	var muted := not AudioServer.is_bus_mute(0)
	AudioServer.set_bus_mute(0, muted)
	save_title_setting("audio", "muted", muted)
	show_settings()

func is_fullscreen() -> bool:
	return get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]

func toggle_fullscreen() -> void:
	var fullscreen := not is_fullscreen()
	get_window().mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
	save_title_setting("display", "fullscreen", fullscreen)
	if phase == "settings":
		show_settings(SettingsItem.DISPLAY)

func save_title_setting(section: String, key: String, value: Variant) -> void:
	title_settings.set_value(section, key, value)
	var result := title_settings.save(title_settings_path)
	if result != OK:
		push_warning("Could not save game settings: %s" % error_string(result))

func show_menu() -> void:
	announcer.clear_calls()
	campaign.active = false
	play_music(Campaign.CHINA_MUSIC)
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	view.texture_filter = CanvasItem.TEXTURE_FILTER_PARENT_NODE
	phase = "menu"
	Input.use_accumulated_input = true
	message = ""
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	clear_buttons()
	var names := ["MENU_FIGHTERS", "MENU_TOURNAMENT", "MENU_TRAINING", "MENU_TESTS", "MENU_QUIT"]
	for i in names.size():
		var y: int = [151, 185, 219, 253, 300][i]
		var button := add_button(tr(names[i]), Vector2(36, y), Vector2(243, 28), i != MenuItem.QUIT)
		button.pressed.connect(menu_action.bind(i))
		menu_buttons.append(button)
	set_neighbors(menu_buttons)
	menu_buttons[0].grab_focus()

func menu_action(index: int) -> void:
	match index:
		MenuItem.FIGHTERS:
			show_fighter_selection(false)
		MenuItem.TOURNAMENT:
			show_tournament_setup()
		MenuItem.TRAINING:
			show_training_menu()
		MenuItem.TESTS:
			show_test_menu()
		MenuItem.QUIT:
			get_tree().quit()

func load_language() -> void:
	var settings := ConfigFile.new()
	var locale := DEFAULT_LOCALE
	if settings.load(language_settings_path) == OK:
		var saved: Variant = settings.get_value("language", "locale", DEFAULT_LOCALE)
		if saved is String and saved in TranslationServer.get_loaded_locales():
			locale = saved
	TranslationServer.set_locale(locale)

func show_language_menu() -> void:
	open_submenu("language_menu")
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(36, 114)
	scroll.size = Vector2(243, 172)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	interface.add_child(scroll)
	var choices := VBoxContainer.new()
	choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choices.add_theme_constant_override("separation", 5)
	scroll.add_child(choices)
	var locales := TranslationServer.get_loaded_locales()
	locales.sort()
	var current: Button
	for locale in locales:
		var catalog := TranslationServer.get_translation_object(locale)
		var selected := locale == TranslationServer.get_locale()
		var button := add_button(catalog.get_message(&"LANGUAGE_NAME"), Vector2.ZERO, Vector2(243, 24), selected, choices)
		button.custom_minimum_size.y = 24.0
		button.pressed.connect(select_language.bind(locale))
		overlay_buttons.append(button)
		if selected:
			current = button
	submenu_button(tr("NAV_BACK"), 300, close_language_menu)
	finish_submenu()
	if current:
		current.grab_focus()
		await get_tree().process_frame
		if is_instance_valid(current) and current.has_focus():
			scroll.ensure_control_visible(current)

func select_language(locale: String) -> void:
	if locale != TranslationServer.get_locale():
		var settings := ConfigFile.new()
		settings.set_value("language", "locale", locale)
		var result := settings.save(language_settings_path)
		if result != OK:
			push_warning("Could not save the language setting: %s" % error_string(result))
		TranslationServer.set_locale(locale)
	close_language_menu()

func close_language_menu() -> void:
	show_settings(SettingsItem.LANGUAGE)

func open_submenu(name: String) -> void:
	announcer.clear_calls()
	play_music(Campaign.CHINA_MUSIC)
	var uses_title_art := name in ArenaView.TITLE_ART_PHASES
	if uses_title_art or phase in ArenaView.TITLE_ART_PHASES:
		get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS \
			if uses_title_art else Window.CONTENT_SCALE_MODE_VIEWPORT
		view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR \
			if uses_title_art else CanvasItem.TEXTURE_FILTER_PARENT_NODE
	phase = name
	Input.use_accumulated_input = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	clear_buttons()

func submenu_button(label: String, y: int, callback: Callable, primary: bool = false) -> Button:
	var button := add_button(label, Vector2(36, y), Vector2(243, 24), primary)
	button.pressed.connect(callback)
	overlay_buttons.append(button)
	return button

func finish_submenu() -> void:
	set_neighbors(overlay_buttons)
	overlay_buttons[0].grab_focus()

func show_tournament_setup() -> void:
	open_submenu("tournament_menu")
	setup_button = submenu_button("", 169, change_setup.bind(1))
	submenu_button(tr("TOURNAMENT_CHOOSE_FIGHTERS"), 209, show_fighter_selection.bind(true), true)
	submenu_button(tr("NAV_MAIN_MENU"), 277, show_menu)
	update_setup()
	finish_submenu()

func update_setup() -> void:
	var connected := Input.get_connected_joypads().size()
	setup_options.assign([Vector2i(1, 0)])
	for count in range(1, mini(connected, 3) + 1):
		setup_options.append(Vector2i(0, count))
		if count < 3:
			setup_options.append(Vector2i(1, count))
	setup_index = clampi(setup_index, 0, setup_options.size() - 1)
	var choice := setup_options[setup_index]
	var label := tr("INPUT_KEYBOARD") if choice.x == 1 else ""
	if choice.y > 0:
		var gamepads := tr("INPUT_ONE_GAMEPAD") if choice.y == 1 else tr("INPUT_GAMEPADS") % choice.y
		label += (" + " if choice.x == 1 else "") + gamepads
	if phase == "tournament_menu":
		setup_button.text = "‹  %s  ›" % label

func show_fighter_selection(for_tournament: bool) -> void:
	choosing_for_tournament = for_tournament
	open_submenu("fighter_menu")
	var count := 1
	if for_tournament:
		var setup := setup_options[setup_index]
		count = setup.x + setup.y
	for slot in count:
		var button := submenu_button("", 114 + slot * 40, change_style.bind(slot, 1))
		style_buttons.append(button)
		update_style_label(slot)
	if for_tournament:
		submenu_button(tr("TOURNAMENT_START"), 248, start_campaign, true)
		submenu_button(tr("NAV_BACK"), 283, show_tournament_setup)
	else:
		submenu_button(tr("NAV_DONE"), 248, show_menu, true)
	finish_submenu()

func change_style(slot: int, direction: int) -> void:
	var countries := FighterArt.STYLES.keys()
	player_styles[slot] = countries[posmod(countries.find(player_styles[slot]) + direction, countries.size())]
	update_style_label(slot)

func update_style_label(slot: int) -> void:
	var country := player_styles[slot]
	style_buttons[slot].text = "‹  P%d · %s / %s  ›" % [slot + 1, Campaign.country_name(country), tr(FighterArt.STYLES[country].name)]

func fight_style(slot: int) -> String:
	if campaign.active:
		if tournament_seats[slot] != LocalInput.CPU:
			return player_styles[slot]
		var country: String = Campaign.LOCATIONS[campaign.location].country
		return country if FighterArt.STYLES.has(country) else "Japan"
	return player_styles[0] if slot == 0 else "Japan"

func change_setup(offset: int) -> void:
	setup_index = posmod(setup_index + offset, setup_options.size())
	update_setup()

func start_campaign() -> void:
	update_setup()
	var choice := setup_options[setup_index]
	tournament_seats = seat_devices(connected_pads(), choice)
	campaign.start()
	solo_duel = false
	start_campaign_round()

static func seat_devices(connected: Array[int], choice: Vector2i) -> Array[int]:
	var seats: Array[int] = []
	if choice.x == 1:
		seats.append(LocalInput.KEYBOARD)
	for i in mini(choice.y, mini(connected.size(), 3 - seats.size())):
		seats.append(connected[i])
	while seats.size() < 3:
		seats.append(LocalInput.CPU)
	return seats

func start_campaign_round() -> void:
	var window := get_window()
	var background: Texture2D = Campaign.LOCATIONS[campaign.location].background
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS \
		if background.get_width() > window.content_scale_size.x else Window.CONTENT_SCALE_MODE_VIEWPORT
	pads.clear()
	for slot in campaign.roster:
		pads.append(tournament_seats[slot])
	tournament.start(pads.size(), 0, false)
	tournament.sudden_death = campaign.deciding
	tournament.round_number = campaign.round
	for i in pads.size():
		tournament.humans[i] = pads[i] != LocalInput.CPU
		if tournament.humans[i]:
			tournament.fighters[i].extra_windup = 0
	start_fight()
	if campaign.round == 1 and announcement_level >= AnnouncementLevel.REFEREE:
		announcer.stream = Campaign.COUNTRY_CALLS.get(Campaign.LOCATIONS[campaign.location].country)
		if announcer.stream:
			announcer.play()
	if missing_tournament_device() >= 0:
		show_pause(tr("INPUT_PAD_MISSING"))

func start_training_duel() -> void:
	campaign.active = false
	solo_duel = true
	tournament.start(2, 1, false)
	assign_solo_pad()
	pads.append(LocalInput.CPU)
	start_fight()

func start_fight() -> void:
	announcer.clear_calls()
	play_arena_music()
	phase = "fight"
	clear_player_actions()
	Input.use_accumulated_input = false
	banner = 105
	clear_buttons()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

func start_bonus(kind: String, difficulty: int, computer: bool = false) -> void:
	play_arena_music()
	clear_player_actions()
	practice_cpu = computer
	assign_solo_pad()
	if kind == "balls":
		bonus.start_ball_practice()
	else:
		bonus.start(kind, difficulty)
	Input.use_accumulated_input = not bonus.guided_balls or practice_cpu
	phase = "bonus"
	banner = 0 if bonus.guided_balls else 42
	clear_buttons()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

func show_training_menu() -> void:
	campaign.active = false
	open_submenu("training_menu")
	for i in Survival.TITLES.size():
		var time := survival.best_time(i)
		var label := "%d  %s" % [i + 1, tr(Survival.TITLES[i])]
		if time > 0:
			label += "   %s" % Survival.time_text(time)
		submenu_button(label, 124 + i * 30, start_survival.bind(i), true)
	submenu_button(tr("TRAINING_DUEL"), 244, start_training_duel, true)
	submenu_button(tr("NAV_MAIN_MENU"), 289, show_menu)
	finish_submenu()

func show_test_menu() -> void:
	campaign.active = false
	open_submenu("test_menu")
	submenu_button(tr("TEST_BAG"), 124, start_training.bind(false), true)
	submenu_button(tr("TEST_GUIDED_MOVES"), 154, start_training.bind(true))
	submenu_button(tr("TEST_DEFLECT_BALLS"), 184, start_bonus.bind("balls", 0))
	submenu_button(tr("TEST_CPU_DEFLECT_BALLS"), 214, start_bonus.bind("balls", 0, true))
	submenu_button(tr("TEST_KICK_BOMBS"), 244, start_bonus.bind("bombs", 0))
	submenu_button(tr("NAV_MAIN_MENU"), 289, show_menu)
	finish_submenu()

func start_survival(discipline: int) -> void:
	survival.start(discipline)
	start_solo("survival")

func start_training(guided: bool) -> void:
	training.start(guided)
	training_command = Vector3i.ZERO
	start_solo("training")

func start_solo(name: String) -> void:
	play_arena_music()
	assign_solo_pad()
	phase = name
	clear_player_actions()
	Input.use_accumulated_input = false
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	clear_buttons()

func connected_pads() -> Array[int]:
	var connected := Input.get_connected_joypads()
	connected.sort()
	if preferred_pad in connected:
		connected.erase(preferred_pad)
		connected.insert(0, preferred_pad)
	var devices: Array[int] = []
	devices.assign(connected)
	return devices

func assign_solo_pad() -> void:
	var connected := connected_pads()
	pads.assign([connected[0] if not connected.is_empty() else LocalInput.KEYBOARD])

func on_pad_connection(device: int, connected: bool) -> void:
	if phase == "tournament_menu":
		update_setup()
	elif phase == "fighter_menu" and choosing_for_tournament:
		show_tournament_setup()
	if not connected:
		controls.forget(device)
		menu_axis.erase(device)
		var slot := pads.find(device)
		if slot >= 0:
			if campaign.active:
				if phase == "fight":
					show_pause(tr("INPUT_PAD_MISSING"))
			else:
				pads[slot] = LocalInput.KEYBOARD
				if phase in ["fight", "bonus", "training", "survival"]:
					show_pause(tr("INPUT_PAD_DISCONNECTED"))
		return
	if not campaign.active and phase in ["training", "survival", "bonus"] and pads[0] == LocalInput.KEYBOARD:
		pads[0] = device

func missing_tournament_device() -> int:
	for device in pads:
		if device >= 0 and device not in Input.get_connected_joypads():
			return device
	return LocalInput.KEYBOARD

func on_focus_lost() -> void:
	if phase in ["fight", "bonus", "training", "survival"]:
		show_pause()

func _physics_process(delta: float) -> void:
	if phase == "round_end":
		announcer.advance_result(delta)
	if phase == "fight":
		if banner > 0 and tournament.frames_left == Tournament.ROUND_FRAMES:
			clear_player_actions()
			if banner == FIGHT_CUE_FRAMES + 1 and announcer.playing:
				return
			if banner == FIGHT_CUE_FRAMES + 1 and announcement_level >= AnnouncementLevel.REFEREE:
				var arena: Dictionary = Campaign.LOCATIONS[campaign.location if campaign.active else 0]
				announcer.say_start(Campaign.COUNTRY_CALLS[arena.country])
		banner = maxi(0, banner - 1)
		if banner > 0 and tournament.frames_left == Tournament.ROUND_FRAMES:
			return
		var commands: Array[Vector3i] = []
		for i in tournament.fighters.size():
			if not tournament.humans[i]:
				commands.append(tournament.computer_command(i))
			else:
				commands.append(fighter_input(i))
		tournament.tick(commands)
		for hit in tournament.scored_hits:
			hit_sound.play()
		if tournament.finished:
			if campaign.active:
				var human_seats: Array[bool] = []
				for device in tournament_seats:
					human_seats.append(device != LocalInput.CPU)
				campaign.record_round(tournament.winners, human_seats)
			show_result("round_end")
		elif tournament.hits > 0 and announcement_level >= AnnouncementLevel.HIGHLIGHTS:
			announcer.comment_hit(tournament.scored_hits, announcement_level == AnnouncementLevel.ALL)
	elif phase == "bonus":
		banner = maxi(0, banner - 1)
		var previous_score := bonus.score
		var command: Vector3i
		if practice_cpu:
			command = bonus.computer_shield_command()
		else:
			command = controls.ball_practice_command(pads[0]) if bonus.kind == "balls" else controls.combat_command(pads[0], true)
		bonus.tick(command)
		if bonus.score > previous_score:
			tick_sound.play()
		if bonus.finished:
			if not bonus.survived:
				hit_sound.play()
			show_result("bonus_end")
	elif phase == "training":
		var previous_hits := training.hits
		var command := fighter_input(0)
		training_command = command if training.next_wait == 0 else Vector3i.ZERO
		training.tick(command)
		if training.hits > previous_hits:
			tick_sound.play()
		if training.finished:
			show_result("training_end")
	elif phase == "survival":
		var previous_cleared := survival.cleared
		survival.tick(fighter_input(0))
		if survival.cleared > previous_cleared:
			tick_sound.play()
		if survival.finished:
			hit_sound.play()
			show_result("survival_end")
	elif result_delay > 0:
		result_delay -= 1
		if result_delay == 0 and not overlay_buttons.is_empty():
			overlay_buttons[0].disabled = false
			overlay_buttons[0].grab_focus()

func fighter_input(slot: int) -> Vector3i:
	if phase == "fight" and (tournament.is_repositioning(slot) or tournament.fighters[slot].down > 0):
		controls.clear_actions(pads[slot])
		tournament.fighters[slot].clear_buffer()
		pending_turns.erase(slot)
	if pending_turns.erase(slot):
		return Fighter.TURN_COMMAND
	return controls.combat_command(pads[slot], not campaign.active)

func clear_player_actions() -> void:
	pending_turns.clear()
	controls.clear_actions()
	training.fighter.clear_buffer()
	survival.fighter.clear_buffer()
	for fighter in tournament.fighters:
		fighter.clear_buffer()

func result_winner_slot() -> int:
	if campaign.active and campaign.finished:
		return campaign.winner
	if tournament.winners.size() != 1:
		return -1
	var index: int = tournament.winners[0]
	return campaign.roster[index] if campaign.active else index

func won_tournament() -> bool:
	return campaign.active and campaign.finished and not campaign.has_next_location() \
		and tournament_seats[campaign.winner] != LocalInput.CPU

func show_result(state: String) -> void:
	phase = state
	if state == "round_end" and announcement_level >= AnnouncementLevel.REFEREE:
		var ending := ""
		if campaign.active and campaign.finished and not campaign.qualified:
			ending = "tournament-won" if won_tournament() else "game-over"
		announcer.say_result(result_winner_slot(), ending)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	clear_buttons()
	var label := tr("NAV_CONTINUE")
	if state != "round_end" or solo_duel:
		label = tr("NAV_RETRY")
	elif campaign.finished:
		label = tr("NAV_MAIN_MENU")
		if campaign.qualified:
			var country: String = Campaign.LOCATIONS[campaign.location + 1].country
			label = tr("TOURNAMENT_NEXT_COUNTRY") % Campaign.country_name(country)
	elif campaign.round == Campaign.ROUNDS_PER_LOCATION:
		label = tr("TOURNAMENT_GO_TO_TIEBREAK")
	result_delay = 52
	var primary := add_button(label, Vector2(206, 209), Vector2(109, 25), true)
	primary.disabled = true
	primary.pressed.connect(advance)
	var exit_label := tr("NAV_MAIN_MENU")
	var exit_action := show_menu
	if state in ["training_end", "bonus_end"]:
		exit_label = tr("MENU_TESTS")
		exit_action = show_test_menu
	elif state == "survival_end" or solo_duel:
		exit_label = tr("MENU_TRAINING")
		exit_action = show_training_menu
	var secondary := add_button(exit_label, Vector2(325, 209), Vector2(109, 25))
	secondary.pressed.connect(exit_action)
	overlay_buttons.assign([primary, secondary])
	set_neighbors(overlay_buttons, true)

func advance() -> void:
	if phase == "training_end":
		start_training(true)
	elif phase == "survival_end":
		start_survival(survival.mode)
	elif phase == "round_end":
		if solo_duel:
			start_training_duel()
		elif campaign.finished:
			if campaign.qualified:
				for slot in tournament_seats.size():
					if slot != campaign.winner:
						tournament_seats[slot] = LocalInput.CPU
				campaign.next_location()
				start_campaign_round()
			else:
				show_menu()
		else:
			campaign.next_round()
			start_campaign_round()
	elif phase == "bonus_end":
		start_bonus(bonus.kind, 0, practice_cpu)

func show_pause(reason: String = "") -> void:
	announcer.stream_paused = true
	clear_player_actions()
	paused_from = phase
	phase = "pause"
	message = reason
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	clear_buttons()
	var resume := add_button(tr("NAV_RESUME"), Vector2(206, 209), Vector2(109, 25), true)
	var to_tests := paused_from in ["training", "bonus"]
	var to_training := paused_from == "survival" or (paused_from == "fight" and solo_duel)
	var leave := add_button(tr("MENU_TESTS") if to_tests else (tr("MENU_TRAINING") if to_training else tr("NAV_MAIN_MENU")), Vector2(325, 209), Vector2(109, 25))
	resume.pressed.connect(resume_play)
	leave.pressed.connect(show_test_menu if to_tests else (show_training_menu if to_training else show_menu))
	overlay_buttons.assign([resume, leave])
	set_neighbors(overlay_buttons, true)
	resume.grab_focus()

func resume_play() -> void:
	if campaign.active and missing_tournament_device() >= 0:
		message = tr("INPUT_PAD_MISSING")
		return
	phase = paused_from
	announcer.stream_paused = false
	clear_player_actions()
	message = ""
	clear_buttons()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

func show_help() -> void:
	announcer.stream_paused = true
	clear_player_actions()
	help_from = phase
	phase = "help"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	clear_buttons()
	var close := add_button(tr("NAV_BACK"), Vector2(250, 306), Vector2(140, 25), true)
	close.pressed.connect(close_help)
	overlay_buttons.append(close)
	close.grab_focus()

func close_help() -> void:
	clear_player_actions()
	match help_from:
		"settings":
			show_settings(SettingsItem.CONTROLS)
		"menu":
			show_menu()
		_:
			phase = help_from
			announcer.stream_paused = false
			clear_buttons()
			Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

func clear_buttons() -> void:
	result_delay = 0
	menu_buttons.clear()
	overlay_buttons.clear()
	settings_focus.clear()
	volume_slider = null
	style_buttons.clear()
	for child in interface.get_children():
		interface.remove_child(child)
		child.queue_free()

func add_button(label: String, at: Vector2, dimensions: Vector2, primary: bool = false, parent: Control = null) -> Button:
	var button := Button.new()
	button.text = label
	button.position = at
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT if dimensions.x > 150 else HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_font_override("font", MONO_FONT)
	button.add_theme_font_size_override("font_size", 10)
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.add_theme_color_override("font_color", Color("f4ede3"))
	button.add_theme_color_override("font_focus_color", Color("ffcc80"))
	button.add_theme_color_override("font_hover_color", Color("ffdcaa"))
	button.add_theme_stylebox_override("normal", button_style(Color("202b42") if primary else Color("151e32"), Color("485874")))
	button.add_theme_stylebox_override("hover", button_style(Color("33415c"), Color("788399")))
	button.add_theme_stylebox_override("pressed", button_style(Color("4b3d48"), Color("f2a85d")))
	button.add_theme_stylebox_override("disabled", button_style(Color("151e32"), Color("343c51")))
	var focus := button_style(Color.TRANSPARENT, Color("eeb475"))
	focus.draw_center = false
	button.add_theme_stylebox_override("focus", focus)
	(parent if parent else interface).add_child(button)
	button.size = dimensions
	return button

func button_style(fill: Color, edge: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_border_width_all(1)
	style.border_color = edge
	style.content_margin_left = 9.0
	style.content_margin_right = 9.0
	style.content_margin_top = 2.0
	style.content_margin_bottom = 2.0
	style.anti_aliasing = false
	return style

func set_neighbors(buttons: Array, horizontal: bool = false) -> void:
	for i in buttons.size():
		var previous: NodePath = buttons[posmod(i - 1, buttons.size())].get_path()
		var next: NodePath = buttons[(i + 1) % buttons.size()].get_path()
		buttons[i].focus_neighbor_top = previous
		buttons[i].focus_neighbor_bottom = next
		if horizontal:
			buttons[i].focus_neighbor_left = previous
			buttons[i].focus_neighbor_right = next

func _input(event: InputEvent) -> void:
	controls.receive(event)
	if phase not in ["fight", "training", "survival", "bonus"]:
		controls.clear_actions()
	if event is InputEventJoypadButton and event.pressed and phase == "pause" and campaign.active:
		var missing := missing_tournament_device()
		if missing >= 0 and event.device not in tournament_seats and event.device in Input.get_connected_joypads():
			tournament_seats[tournament_seats.find(missing)] = event.device
			pads[pads.find(missing)] = event.device
			message = tr("INPUT_PAD_RECONNECTED")
			return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		toggle_fullscreen()
		get_viewport().set_input_as_handled()
		return
	if phase in ["fight", "training", "survival"] and queue_turn(event):
		get_viewport().set_input_as_handled()
		return
	if phase == "bonus" and bonus.guided_balls and not practice_cpu:
		# Preserve even a turn pressed and released between physics ticks.
		# Ball travel still advances only in the fixed physics update.
		bonus.aim_shield(controls.ball_practice_command(pads[0]))
	if event is InputEventJoypadButton and event.pressed:
		if phase in ["title", "settings", "menu", "training_menu", "tournament_menu", "test_menu", "language_menu"]:
			preferred_pad = event.device
		match event.button_index:
			JOY_BUTTON_START:
				back_or_pause()
			JOY_BUTTON_B:
				if phase not in ["fight", "bonus", "training", "survival"]:
					back_or_pause()
			JOY_BUTTON_Y:
				if phase in ["menu", "fight", "bonus", "training", "survival"]:
					show_help()
			JOY_BUTTON_BACK:
				if phase == "training" and training.next_wait == 0:
					clear_player_actions()
					training.reset_stance()
			JOY_BUTTON_DPAD_UP:
				move_focus(-1)
			JOY_BUTTON_DPAD_DOWN:
				move_focus(1)
			JOY_BUTTON_DPAD_LEFT:
				move_horizontal(-1)
			JOY_BUTTON_DPAD_RIGHT:
				move_horizontal(1)
			JOY_BUTTON_A:
				activate_focus()
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadMotion:
		if event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			var axes: Dictionary = menu_axis.get_or_add(event.device, {})
			var previous: int = axes.get(event.axis, 0)
			var direction := int(signf(event.axis_value)) if absf(event.axis_value) >= 0.7 else 0
			if absf(event.axis_value) < 0.35 or direction != 0:
				axes[event.axis] = direction
			if direction != 0 and direction != previous:
				if phase in ["title", "settings", "menu", "training_menu", "tournament_menu", "test_menu", "language_menu"]:
					preferred_pad = event.device
				if event.axis == JOY_AXIS_LEFT_Y:
					move_focus(direction)
				else:
					move_horizontal(direction)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			back_or_pause()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_R and phase == "training" and training.next_wait == 0:
			clear_player_actions()
			training.reset_stance()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_H and phase in ["menu", "fight", "bonus", "training", "survival"]:
			show_help()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ENTER and phase not in ["fight", "bonus", "training", "survival"]:
			activate_focus()
			get_viewport().set_input_as_handled()
		elif event.keycode in [KEY_LEFT, KEY_RIGHT] and phase not in ["fight", "bonus", "training", "survival"]:
			move_horizontal(-1 if event.keycode == KEY_LEFT else 1)
			get_viewport().set_input_as_handled()

func queue_turn(event: InputEvent) -> bool:
	var slot := -1
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E:
		slot = pads.find(LocalInput.KEYBOARD) if campaign.active else 0
	if slot < 0 or slot >= pads.size():
		return false
	if phase == "fight" and (not tournament.humans[slot] or banner > 0 or tournament.is_repositioning(slot)):
		return false
	pending_turns[slot] = true
	return true

func back_or_pause() -> void:
	match phase:
		"menu":
			show_title()
		"settings":
			show_title(TitleItem.SETTINGS)
		"credits":
			show_title(TitleItem.CREDITS)
		"fight", "bonus", "training", "survival":
			show_pause()
		"pause":
			resume_play()
		"help":
			close_help()
		"round_end":
			show_training_menu() if solo_duel else show_menu()
		"bonus_end", "training_end":
			show_test_menu()
		"survival_end":
			show_training_menu()
		"training_menu", "test_menu", "tournament_menu":
			show_menu()
		"language_menu":
			close_language_menu()
		"fighter_menu":
			show_tournament_setup() if choosing_for_tournament else show_menu()

func move_focus(offset: int) -> void:
	var buttons: Array = menu_buttons if phase == "menu" else overlay_buttons
	if phase == "settings":
		buttons = settings_focus
	if buttons.is_empty() or result_delay > 0:
		return
	var index := buttons.find(get_viewport().gui_get_focus_owner())
	buttons[posmod(index + offset, buttons.size())].grab_focus()

func move_horizontal(offset: int) -> void:
	var focused := get_viewport().gui_get_focus_owner()
	if volume_slider != null and focused == volume_slider:
		volume_slider.value += offset * 5
		return
	if phase == "settings" and focused == overlay_buttons[SettingsItem.ANNOUNCEMENTS]:
		change_announcement_level(offset)
		return
	if phase == "fighter_menu" and focused in style_buttons:
		change_style(style_buttons.find(focused), offset)
		return
	if phase == "tournament_menu" and focused == setup_button:
		change_setup(offset)
		return
	if phase != "menu":
		move_focus(offset)

func activate_focus() -> void:
	var button := get_viewport().gui_get_focus_owner() as Button
	if button and not button.disabled:
		button.pressed.emit()

func make_sound(bright: bool) -> AudioStreamPlayer:
	var sample := AudioStreamWAV.new()
	sample.mix_rate = 22050
	var frames := 2200 if bright else 3100
	var data := PackedByteArray()
	data.resize(frames)
	var angle := 0.0
	var noise := RandomNumberGenerator.new()
	noise.seed = 71
	for i in frames:
		var time := float(i) / frames
		angle += TAU * (lerpf(530.0, 890.0, time) if bright else lerpf(168.0, 49.0, time)) / sample.mix_rate
		var value := sin(angle) * 0.65 + noise.randf_range(-0.35, 0.35) * (0.25 if bright else 1.0)
		data[i] = posmod(int(110.0 * value * pow(1.0 - time, 2.0)), 256)
	sample.data = data
	var player := AudioStreamPlayer.new()
	player.stream = sample
	player.volume_db = -13.0
	add_child(player)
	return player

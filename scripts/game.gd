extends Node2D

const Tournament = preload("res://scripts/tournament.gd")
const BonusRound = preload("res://scripts/bonus_round.gd")
const Survival = preload("res://scripts/survival.gd")
const Campaign = preload("res://scripts/campaign.gd")
const Courtyard = preload("res://scripts/courtyard.gd")
const Fighter = preload("res://scripts/fighter.gd")
const LocalInput = preload("res://scripts/local_input.gd")
const ArenaView = preload("res://scripts/arena_view.gd")
const FighterArt = preload("res://scripts/fighter_art.gd")
const MONO_FONT = preload("res://assets/IBMPlexMono-Medium.ttf")
const TITLE_MENU_THEME := preload("res://assets/title_menu_theme.tres")
const FIGHT_CUE_FRAMES := 25
const DEFAULT_LOCALE := "en"
const LANGUAGE_SETTINGS_PATH := "user://language.cfg"
const TITLE_SETTINGS_PATH := "user://settings.cfg"
const DEFAULT_MUSIC_VOLUME := 50
const MUSIC_BUS := &"Music"
const VOICE_BUS := &"Voice"
const PLAY_PHASES := ["fight", "courtyard", "bonus", "survival"]
const PAD_MENUS := ["title", "settings", "audio_settings", "menu", "training_menu", "tournament_menu", "language_menu", "fighter_menu", "player_profiles"]
const MENU_BUTTONS := [
	JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_START, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN,
	JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT,
]
const MENU_NAVIGATION_KEYS := [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_TAB, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]
const ANNOUNCEMENT_LEVEL_KEYS := ["SETTINGS_OFF", "SETTINGS_REFEREE", "SETTINGS_HIGHLIGHTS", "SETTINGS_ALL"]

enum TitleItem { PLAY, LANGUAGE, SETTINGS, CREDITS, QUIT }
enum SettingsItem { AUDIO, DISPLAY, CONTROLS, BACK }
enum AudioItem { SOUND, ANNOUNCEMENTS }
enum AnnouncementLevel { OFF, REFEREE, HIGHLIGHTS, ALL }
enum MenuItem { TOURNAMENT, TRAINING, PROFILES, BACK }

var tournament := Tournament.new()
var menu_sparring := preload("res://scripts/menu_sparring.gd").new()
var bonus := BonusRound.new()
var survival := Survival.new()
var campaign := Campaign.new()
var courtyard := Courtyard.new()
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
var profiles := preload("res://scripts/player_profiles.gd").new()
var profile_menu := preload("res://scripts/profile_menu.gd").new()
var profile_ids: Array[String] = ["", "", ""]
var style_buttons: Array[Button] = []
var solo_duel := false
var preferred_pad := -1
var menu_axis: Dictionary = {}
var pending_turns: Dictionary = {}
var paused_from := "fight"
var help_from := "menu"
var help_menu_focus := MenuItem.TOURNAMENT
var help_keyboard := true
var editing_keys := false
var pad_profile := 0
var pad_profile_button: Button
var capture_device := -1
var activating_device := -1
var binding_action := ""
var binding_feedback := ""
var captured_key: Key = KEY_NONE
var banner := 0
var message := ""
var result_delay := 0
var show_round_before_qualification := false
var hit_sound: AudioStreamPlayer
var tick_sound: AudioStreamPlayer
var gong_sound := AudioStreamPlayer.new()
var music := AudioStreamPlayer.new()
var announcer := preload("res://scripts/fight_announcer.gd").new()
var language_settings_path := LANGUAGE_SETTINGS_PATH
var title_settings := ConfigFile.new()
var title_settings_path := TITLE_SETTINGS_PATH
var music_volume := DEFAULT_MUSIC_VOLUME
var announcement_level: int = AnnouncementLevel.ALL
var volume_slider: HSlider
var audio_focus: Array[Control] = []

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
	gong_sound.stream = preload("res://assets/audio/gong.wav")
	add_child(gong_sound)
	music.name = "Music"
	music.bus = MUSIC_BUS
	add_child(music)
	announcer.bus = VOICE_BUS
	add_child(announcer)
	profile_menu.game = self
	add_child(profile_menu)
	load_player_profiles()
	Input.joy_connection_changed.connect(on_pad_connection)
	get_window().focus_exited.connect(on_focus_lost)
	show_title()

func show_title(focus_index: int = TitleItem.PLAY) -> void:
	open_submenu("title")
	for label in ["MENU_PLAY", "MENU_LANGUAGE", "MENU_SETTINGS", "MENU_CREDITS", "MENU_QUIT"]:
		var index := overlay_buttons.size()
		overlay_buttons.append(add_brush_button(tr(label), Vector2(35, 183 + index * 33), 151))
	overlay_buttons[TitleItem.PLAY].pressed.connect(show_menu)
	overlay_buttons[TitleItem.LANGUAGE].pressed.connect(show_language_menu)
	overlay_buttons[TitleItem.SETTINGS].pressed.connect(show_settings)
	overlay_buttons[TitleItem.CREDITS].pressed.connect(show_credits)
	overlay_buttons[TitleItem.QUIT].pressed.connect(quit_game)
	set_neighbors(overlay_buttons)
	overlay_buttons[focus_index].grab_focus()

func show_settings(focus_index: int = SettingsItem.AUDIO) -> void:
	open_submenu("settings")
	var display := tr("SETTINGS_FULLSCREEN") if is_fullscreen() else tr("SETTINGS_WINDOWED")
	settings_button(tr("SETTINGS_AUDIO"), 147, show_audio_settings)
	settings_button(tr("SETTINGS_DISPLAY") % display, 177, toggle_fullscreen)
	settings_button(tr("MENU_CONTROLS"), 207, show_help)
	settings_button(tr("NAV_BACK"), 237, show_title.bind(TitleItem.SETTINGS))
	set_neighbors(overlay_buttons)
	overlay_buttons[focus_index].grab_focus()

func show_audio_settings() -> void:
	open_submenu("audio_settings")
	settings_button(sound_setting_text(), 147, toggle_sound)
	volume_slider = HSlider.new()
	volume_slider.name = "MusicVolume"
	volume_slider.position = Vector2(130, 177)
	volume_slider.size = Vector2(109, 22)
	volume_slider.max_value = 100.0
	volume_slider.step = 1.0
	volume_slider.set_value_no_signal(music_volume)
	volume_slider.accessibility_name = tr("SETTINGS_VOLUME")
	volume_slider.value_changed.connect(set_music_volume)
	interface.add_child(volume_slider)
	var announcements := settings_button(announcement_setting_text(), 207, change_announcement_level.bind(1))
	announcements.add_theme_font_size_override("font_size", 13)
	settings_button(tr("NAV_BACK"), 267, show_settings)
	audio_focus.assign(overlay_buttons)
	audio_focus.insert(AudioItem.SOUND + 1, volume_slider)
	set_neighbors(audio_focus)
	overlay_buttons[AudioItem.SOUND].grab_focus()

func settings_button(label: String, y: int, callback: Callable) -> Button:
	var button := add_brush_button(label, Vector2(26, y), 253)
	button.add_theme_font_override("font", ArenaView.SETTINGS_FONT)
	button.pressed.connect(callback)
	overlay_buttons.append(button)
	return button

func show_credits() -> void:
	open_submenu("credits")
	var back := add_brush_button(tr("NAV_BACK"), Vector2(26, 264), 253)
	back.pressed.connect(show_title.bind(TitleItem.CREDITS))
	overlay_buttons.append(back)
	finish_submenu()

func load_title_settings() -> void:
	title_settings.load(title_settings_path)
	controls.keys.load_settings(title_settings)
	controls.pad_bindings.load_settings(title_settings)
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
	overlay_buttons[AudioItem.ANNOUNCEMENTS].text = announcement_setting_text()
	save_title_setting("audio", "announcement_level", announcement_level)

func play_music(track: AudioStreamMP3) -> void:
	if music.stream == track and music.playing:
		return
	music.stream = track
	music.play()

func play_arena_music() -> void:
	var location := campaign.location if campaign.active else 0
	play_music(Campaign.LOCATIONS[location].music)

func sound_setting_text() -> String:
	var sound := tr("SETTINGS_OFF") if AudioServer.is_bus_mute(0) else tr("SETTINGS_ON")
	return tr("SETTINGS_SOUND") % sound

func toggle_sound() -> void:
	var muted := not AudioServer.is_bus_mute(0)
	AudioServer.set_bus_mute(0, muted)
	save_title_setting("audio", "muted", muted)
	overlay_buttons[AudioItem.SOUND].text = sound_setting_text()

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

func show_menu(focus_index: int = MenuItem.TOURNAMENT) -> void:
	campaign.active = false
	open_submenu("menu")
	menu_sparring.start()
	message = ""
	var names := ["MENU_TOURNAMENT", "MENU_TRAINING", "MENU_PROFILES", "NAV_BACK"]
	for i in names.size():
		var button := add_brush_button(tr(names[i]), Vector2(36, 151 + i * 33), 248)
		button.pressed.connect(menu_action.bind(i))
		menu_buttons.append(button)
	set_neighbors(menu_buttons)
	menu_buttons[focus_index].grab_focus()

func menu_action(index: int) -> void:
	match index:
		MenuItem.TOURNAMENT:
			show_tournament_setup()
		MenuItem.TRAINING:
			show_training_menu()
		MenuItem.PROFILES:
			profile_menu.open(0, "menu")
		MenuItem.BACK:
			show_title()

func quit_game() -> void:
	music.stop()
	# Let the audio mixer release the playing title track before shutdown.
	await get_tree().create_timer(0.15).timeout
	get_tree().quit()

func load_language() -> void:
	var locale := DEFAULT_LOCALE
	if not OS.has_feature("web"):
		var settings := ConfigFile.new()
		if settings.load(language_settings_path) == OK:
			var saved: Variant = settings.get_value("language", "locale", "")
			if saved is String and saved in TranslationServer.get_loaded_locales():
				locale = saved
	TranslationServer.set_locale(locale)

func show_language_menu() -> void:
	open_submenu("language_menu")
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(30, 144)
	scroll.size = Vector2(175, 108)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	interface.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 5)
	margin.add_theme_constant_override("margin_right", 5)
	scroll.add_child(margin)
	var choices := VBoxContainer.new()
	choices.add_theme_constant_override("separation", 5)
	margin.add_child(choices)
	var locales := TranslationServer.get_loaded_locales()
	locales.sort()
	var current: Button
	for locale in locales:
		var catalog := TranslationServer.get_translation_object(locale)
		var button := add_brush_button(catalog.get_message(&"LANGUAGE_NAME"), Vector2.ZERO, 151)
		button.custom_minimum_size = Vector2(151, 28)
		button.reparent(choices, false)
		button.pressed.connect(select_language.bind(locale))
		overlay_buttons.append(button)
		if locale == TranslationServer.get_locale():
			current = button
	var back := add_brush_button(tr("NAV_BACK"), Vector2(35, 264), 151)
	back.pressed.connect(close_language_menu)
	overlay_buttons.append(back)
	finish_submenu()
	if current:
		current.grab_focus()
		get_tree().process_frame.connect(scroll.ensure_control_visible.bind(current), CONNECT_ONE_SHOT)

func select_language(locale: String) -> void:
	if locale != TranslationServer.get_locale():
		if not OS.has_feature("web"):
			var settings := ConfigFile.new()
			settings.set_value("language", "locale", locale)
			var result := settings.save(language_settings_path)
			if result != OK:
				push_warning("Could not save the language setting: %s" % error_string(result))
		TranslationServer.set_locale(locale)
	close_language_menu()

func close_language_menu() -> void:
	show_title(TitleItem.LANGUAGE)

func open_submenu(name: String) -> void:
	announcer.clear_calls()
	play_music(Campaign.CHINA_MUSIC)
	var hd_menu := name in ["menu", "training_menu"] or name in ArenaView.TITLE_ART_PHASES
	if hd_menu or phase in ["menu", "training_menu"] or phase in ArenaView.TITLE_ART_PHASES:
		get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS \
			if hd_menu else Window.CONTENT_SCALE_MODE_VIEWPORT
		view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS \
			if hd_menu else CanvasItem.TEXTURE_FILTER_PARENT_NODE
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
	submenu_button(tr("TOURNAMENT_CHOOSE_FIGHTERS"), 209, show_fighter_selection, true)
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

func show_fighter_selection() -> void:
	open_submenu("fighter_menu")
	var setup := setup_options[setup_index]
	for slot in (setup.x + setup.y):
		var button := submenu_button("", 93 + slot * 50, change_style.bind(slot, 1))
		style_buttons.append(button)
		update_style_label(slot)
		submenu_button(tr("PROFILE_SEAT") % [slot + 1, profile_name(slot)], 117 + slot * 50, profile_menu.open.bind(slot, "fighter_menu"))
	submenu_button(tr("TOURNAMENT_START"), 248, start_campaign, true)
	submenu_button(tr("NAV_BACK"), 283, show_tournament_setup)
	finish_submenu()

func change_style(slot: int, direction: int) -> void:
	var countries := FighterArt.STYLES.keys()
	var country: String = countries[posmod(countries.find(player_styles[slot]) + direction, countries.size())]
	if profile_ids[slot] != "" and not profiles.set_style(profile_ids[slot], country):
		profile_menu.open(slot, "fighter_menu")
		profile_menu.show_status(profiles.error_key)
		return
	player_styles[slot] = country
	update_style_label(slot)

func load_player_profiles() -> void:
	profiles.load_profiles()
	# Pre-profile best times have no known owner. Keep them together under their own name.
	var legacy_id := ""
	if profiles.players.is_empty() and FileAccess.file_exists(survival.record_path):
		survival.load_records()
		var best_times := {}
		for i in Survival.KEYS.size():
			var best := survival.best_time(i)
			if best > 0:
				best_times[Survival.KEYS[i]] = best
		if not best_times.is_empty():
			legacy_id = profiles.create_profile(tr("PROFILE_LEGACY"), best_times)
	for slot in profile_ids.size():
		var id: Variant = title_settings.get_value("player_profiles", str(slot), legacy_id if slot == 0 else "")
		if id is String and profiles.players.has(id) and id not in profile_ids:
			profile_ids[slot] = id
			player_styles[slot] = profiles.players[id].style
	if legacy_id != "" and not title_settings.has_section_key("player_profiles", "0"):
		select_player_profile(0, legacy_id)
	else:
		bind_training_profile()

func profile_name(slot: int) -> String:
	var player: Dictionary = profiles.players.get(profile_ids[slot], {})
	return player.get("name", tr("PROFILE_GUEST"))

func select_player_profile(slot: int, id: String) -> bool:
	if id != "" and not profiles.players.has(id):
		return false
	var seats := profile_ids.duplicate()
	var previous := seats.find(id)
	if id != "" and previous >= 0 and previous != slot:
		seats[previous] = ""
	seats[slot] = id
	var settings_before := title_settings.encode_to_text()
	for index in seats.size():
		title_settings.set_value("player_profiles", str(index), seats[index])
	if title_settings.save(title_settings_path) != OK:
		title_settings.clear()
		title_settings.parse(settings_before)
		return false
	for index in seats.size():
		if profile_ids[index] != seats[index]:
			player_styles[index] = profiles.players[seats[index]].style if seats[index] != "" else "Japan"
	profile_ids = seats
	bind_training_profile()
	return true

func bind_training_profile() -> void:
	survival.records.clear()
	var id := profile_ids[0]
	if id != "":
		var times: Dictionary = profiles.players[id].records
		for key in times:
			survival.records.set_value("times", key, times[key])
	survival.save_player_record = save_training_record

func save_training_record(key: String, frames: int) -> bool:
	return false if profile_ids[0].is_empty() else profiles.set_record(profile_ids[0], key, frames)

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
	tournament.rematch = campaign.stage == "rematch"
	tournament.round_number = campaign.round
	for i in pads.size():
		tournament.humans[i] = pads[i] != LocalInput.CPU
		if tournament.humans[i]:
			tournament.fighters[i].extra_windup = 0
	start_fight()
	if tournament.rematch and announcement_level >= AnnouncementLevel.REFEREE:
		announcer.say("rematch")
	elif campaign.round == 1 and announcement_level >= AnnouncementLevel.REFEREE:
		announcer.stream = Campaign.COUNTRY_CALLS.get(Campaign.LOCATIONS[campaign.location].country)
		if announcer.stream:
			announcer.play()
	if missing_tournament_device() >= 0:
		show_pause(tr("INPUT_PAD_MISSING"))

func start_courtyard() -> void:
	courtyard.start()
	banner = 0
	if not campaign.active:
		start_solo("courtyard")
		get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		return
	announcer.clear_calls()
	clear_player_actions()
	pads.assign([tournament_seats[campaign.ranking[1]]])
	phase = "courtyard"
	clear_buttons()
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	Input.use_accumulated_input = false
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	if missing_tournament_device() >= 0:
		show_pause(tr("INPUT_PAD_MISSING"))

func human_tournament_seats() -> Array[bool]:
	var humans: Array[bool] = []
	for device in tournament_seats:
		humans.append(device != LocalInput.CPU)
	return humans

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
	if not campaign.active:
		set_training_viewport()
	phase = "fight"
	clear_player_actions()
	Input.use_accumulated_input = false
	banner = 105
	clear_buttons()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

func start_ball_training() -> void:
	bonus.start_ball_practice()
	banner = 0
	start_solo("bonus")

func show_training_menu() -> void:
	campaign.active = false
	solo_duel = false
	open_submenu("training_menu")
	for i in Survival.TITLES.size():
		var row := training_button(tr(Survival.TITLES[i]), 58 + 31 * i, start_survival.bind(i))
		var best_ticks := survival.best_time(i)
		var record := Label.new()
		record.text = Survival.time_text(best_ticks) if best_ticks > 0 else "—"
		record.position = Vector2(172, 0)
		record.size = Vector2(85, 28)
		record.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		record.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		record.add_theme_font_override("font", MONO_FONT)
		record.add_theme_font_size_override("font_size", 10)
		record.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(record)
	training_button(tr("TRAINING_DUEL"), 182, start_training_duel)
	training_button(tr("TRAINING_DEFLECT_BALLS"), 213, start_ball_training)
	training_button(tr("TRAINING_GONG_COURSE"), 244, start_courtyard)
	training_button(tr("NAV_BACK"), 288, show_menu.bind(MenuItem.TRAINING))
	finish_submenu()

func training_button(label: String, y: int, callback: Callable) -> Button:
	var button := add_brush_button(label, Vector2(25, y), 266)
	button.pressed.connect(callback)
	overlay_buttons.append(button)
	return button

func start_survival(discipline: int) -> void:
	survival.start(discipline)
	start_solo("survival")

func set_training_viewport() -> void:
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	view.texture_filter = CanvasItem.TEXTURE_FILTER_PARENT_NODE

func start_solo(name: String) -> void:
	set_training_viewport()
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
	elif phase == "fighter_menu":
		show_tournament_setup()
	if not connected:
		if editing_keys and not help_keyboard and not binding_action.is_empty() and capture_device == device:
			back_or_pause()
		controls.forget(device)
		menu_axis.erase(device)
		var slot := pads.find(device)
		if slot >= 0:
			if campaign.active:
				if phase in ["fight", "courtyard"]:
					show_pause(tr("INPUT_PAD_MISSING"))
			else:
				pads[slot] = LocalInput.KEYBOARD
				if phase in PLAY_PHASES:
					show_pause(tr("INPUT_PAD_DISCONNECTED"))
		return
	if not campaign.active and phase in ["courtyard", "survival", "bonus"] and pads[0] == LocalInput.KEYBOARD:
		pads[0] = device

func missing_tournament_device() -> int:
	for device in pads:
		if device >= 0 and device not in Input.get_connected_joypads():
			return device
	return LocalInput.KEYBOARD

func on_focus_lost() -> void:
	captured_key = KEY_NONE
	if editing_keys:
		binding_action = ""
		binding_feedback = ""
		refresh_binding_buttons()
	if phase in PLAY_PHASES:
		show_pause()

func _physics_process(delta: float) -> void:
	if phase == "menu":
		menu_sparring.tick()
	if phase == "round_end":
		announcer.advance_result(delta)
	if phase == "fight":
		if banner > 0 and tournament.frames_left == Tournament.ROUND_FRAMES:
			clear_player_actions()
			if banner == FIGHT_CUE_FRAMES + 1 and announcer.playing:
				return
			if banner == FIGHT_CUE_FRAMES + 1 and announcement_level >= AnnouncementLevel.REFEREE and not tournament.rematch:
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
				var combat_points: Array[int] = []
				for fighter in tournament.fighters:
					combat_points.append(fighter.points)
				campaign.record_round(tournament.winners, human_tournament_seats(), combat_points)
			show_result("round_end")
		elif tournament.hits > 0 and announcement_level >= AnnouncementLevel.HIGHLIGHTS:
			announcer.comment_hit(tournament.scored_hits, announcement_level == AnnouncementLevel.ALL)
	elif phase == "courtyard":
		var mistakes_before := courtyard.mistakes
		courtyard.tick(controls.combat_command(pads[0], not campaign.active))
		if courtyard.mistakes > mistakes_before:
			hit_sound.play()
		if courtyard.ring_age == 0:
			gong_sound.play()
		if courtyard.finished:
			if not campaign.active:
				show_result("courtyard_end")
				return
			campaign.resolve_courtyard(courtyard.won, human_tournament_seats())
			if courtyard.won:
				start_campaign_round()
			else:
				show_result("round_end")
	elif phase == "bonus":
		var previous_score := bonus.score
		bonus.tick(controls.ball_practice_command(pads[0]))
		if bonus.score > previous_score:
			tick_sound.play()
		if bonus.finished:
			show_result("bonus_end")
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
	for device in controls.pads:
		var pad: Dictionary = controls.pads[device]
		pad.player = pad_player(device)
		controls.update_actions(device, pad)
	controls.clear_actions()
	survival.fighter.clear_buffer()
	for fighter in tournament.fighters:
		fighter.clear_buffer()

func round_winner_slot() -> int:
	if tournament.winners.size() != 1:
		return -1
	var index: int = tournament.winners[0]
	return campaign.roster[index] if campaign.active else index

func won_tournament() -> bool:
	return campaign.active and campaign.finished and not campaign.has_next_location() \
		and tournament_seats[campaign.winner] != LocalInput.CPU

func show_result(state: String) -> void:
	show_round_before_qualification = state == "round_end" and campaign.active and campaign.qualified \
		and phase != "courtyard" and round_winner_slot() != campaign.winner
	phase = state
	if state == "round_end" and announcement_level >= AnnouncementLevel.REFEREE:
		announce_round_result()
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
	elif campaign.stage == "courtyard":
		label = tr("TOURNAMENT_ENTER_COURT")
	elif campaign.stage == "tiebreak":
		label = tr("TOURNAMENT_GO_TO_TIEBREAK")
	result_delay = 52
	var primary := add_button(label, Vector2(206, 209), Vector2(109, 25), true)
	primary.disabled = true
	primary.pressed.connect(advance)
	if state == "round_end" and campaign.active and campaign.finished and not campaign.qualified:
		primary.position.x = 265
		overlay_buttons.assign([primary])
		return
	var exit_label := tr("NAV_MAIN_MENU")
	var exit_action := show_menu
	if not campaign.active:
		exit_label = tr("NAV_BACK")
		exit_action = show_training_menu
	var secondary := add_button(exit_label, Vector2(325, 209), Vector2(109, 25))
	secondary.pressed.connect(exit_action)
	overlay_buttons.assign([primary, secondary])
	set_neighbors(overlay_buttons, true)

func announce_round_result() -> void:
	if campaign.active and campaign.qualified:
		var qualified: String = announcer.QUALIFICATIONS[campaign.winner]
		if show_round_before_qualification:
			announcer.say_result(announcer.winner_cue(round_winner_slot()), qualified)
		else:
			announcer.say_result(qualified)
	elif campaign.active and campaign.finished:
		announcer.say_result(announcer.winner_cue(campaign.winner), "tournament-won" if won_tournament() else "game-over")
	else:
		announcer.say_result(announcer.winner_cue(round_winner_slot()))

func advance() -> void:
	if phase == "courtyard_end":
		start_courtyard()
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
		elif campaign.stage == "courtyard":
			start_courtyard()
		else:
			campaign.next_round()
			start_campaign_round()
	elif phase == "bonus_end":
		start_ball_training()

func show_pause(reason: String = "") -> void:
	announcer.stream_paused = true
	clear_player_actions()
	paused_from = phase
	phase = "pause"
	message = reason
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	clear_buttons()
	var resume := add_button(tr("NAV_RESUME"), Vector2(206, 209), Vector2(109, 25), true)
	var leave := add_button(tr("NAV_MAIN_MENU") if campaign.active else tr("MENU_TRAINING"), Vector2(325, 209), Vector2(109, 25))
	resume.pressed.connect(resume_play)
	leave.pressed.connect(show_menu if campaign.active else show_training_menu)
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
	if help_from == "menu":
		help_menu_focus = maxi(MenuItem.TOURNAMENT, menu_buttons.find(get_viewport().gui_get_focus_owner()))
	help_keyboard = phase != "settings"
	pad_profile = active_pad_player()
	phase = "help"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show_help_buttons(2 if help_keyboard else 0)

func show_help_buttons(focus_index := 0) -> void:
	editing_keys = false
	binding_action = ""
	clear_buttons()
	var close := add_button(tr("NAV_BACK"), Vector2(46, 306), Vector2(130, 25))
	close.pressed.connect(close_help)
	var switch_layout := add_button(tr("HELP_PAD_BUTTON") if help_keyboard else tr("INPUT_KEYBOARD"), Vector2(222, 306), Vector2(142, 25))
	switch_layout.pressed.connect(switch_help_layout)
	overlay_buttons.assign([close, switch_layout])
	var edit := add_button(tr("BIND_EDIT"), Vector2(401, 306), Vector2(194, 25), true)
	edit.pressed.connect(show_binding_editor)
	overlay_buttons.append(edit)
	if not help_keyboard:
		add_pad_profile_button()
	set_neighbors(overlay_buttons, true)
	overlay_buttons[focus_index].grab_focus()

func switch_help_layout() -> void:
	help_keyboard = not help_keyboard
	show_help_buttons(1)

func pad_player(device: int) -> int:
	return maxi(0, tournament_seats.find(device)) if campaign.active and device >= 0 else 0

func active_pad_player() -> int:
	if campaign.active:
		for device in pads:
			if device >= 0:
				return pad_player(device)
	return 0

func add_pad_profile_button() -> void:
	pad_profile_button = add_button("", Vector2(448, 25), Vector2(151, 24))
	pad_profile_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	pad_profile_button.pressed.connect(change_pad_profile.bind(1))
	overlay_buttons.append(pad_profile_button)
	change_pad_profile(0)

func change_pad_profile(offset: int) -> void:
	pad_profile = posmod(pad_profile + offset, controls.pad_bindings.profiles.size())
	pad_profile_button.text = "‹   %s   ›" % (tr("PAD_PLAYER") % (pad_profile + 1))
	binding_action = ""
	binding_feedback = ""
	if editing_keys:
		refresh_binding_buttons()

func binding_slots() -> Dictionary:
	return controls.keys.DEFAULTS if help_keyboard else controls.pad_bindings.DEFAULTS

func binding_label(slot: String) -> String:
	return tr(controls.keys.LABELS[slot]) if help_keyboard else controls.pad_bindings.action_label(slot)

func show_binding_editor() -> void:
	clear_buttons()
	editing_keys = true
	binding_action = ""
	binding_feedback = ""
	for action: String in binding_slots():
		var y := 80 + overlay_buttons.size() * (25 if help_keyboard else 23)
		var row := add_button(binding_label(action), Vector2(97, y), Vector2(446, 22))
		var key := Label.new()
		key.name = "Binding"
		key.position = Vector2(223, 0)
		key.size = Vector2(210, 22)
		key.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		key.add_theme_font_override("font", MONO_FONT)
		key.add_theme_font_size_override("font_size", 11)
		key.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(key)
		row.pressed.connect(start_binding.bind(action))
		overlay_buttons.append(row)
	var reset := add_button(tr("BIND_DEFAULTS"), Vector2(46, 306), Vector2(194, 25))
	reset.pressed.connect(reset_bindings)
	var back := add_button(tr("NAV_BACK"), Vector2(464, 306), Vector2(130, 25))
	back.pressed.connect(show_help_buttons.bind(2))
	overlay_buttons.append_array([reset, back])
	if not help_keyboard:
		add_pad_profile_button()
	refresh_binding_buttons()
	set_neighbors(overlay_buttons, true)
	overlay_buttons[0].grab_focus()

func refresh_binding_buttons() -> void:
	var index := 0
	for action: String in binding_slots():
		var button := overlay_buttons[index]
		var key: Label = button.get_node("Binding")
		var current: String = controls.keys.label(action) if help_keyboard else controls.pad_bindings.profiles[pad_profile][action]
		key.text = "…" if action == binding_action else current
		button.accessibility_name = "%s · %s" % [button.text, key.text]
		index += 1

func start_binding(action: String) -> void:
	binding_action = action
	if help_keyboard:
		binding_feedback = tr("BIND_PRESS") % binding_label(action)
	else:
		capture_device = activating_device
		if campaign.active and pad_profile < tournament_seats.size() and tournament_seats[pad_profile] >= 0:
			capture_device = tournament_seats[pad_profile]
		binding_feedback = tr("PAD_BIND_PRESS") % binding_label(action)
	refresh_binding_buttons()

func reset_bindings() -> void:
	var error: Error
	if help_keyboard:
		error = controls.keys.save(title_settings, title_settings_path, controls.keys.DEFAULTS.duplicate())
	else:
		error = save_pad_bindings(controls.pad_bindings.DEFAULTS.duplicate())
	binding_action = ""
	binding_feedback = tr("BIND_RESET_DONE") if error == OK else tr("BIND_SAVE_ERROR")
	refresh_binding_buttons()

func save_pad_bindings(values: Dictionary) -> Error:
	var error := controls.pad_bindings.save(title_settings, title_settings_path, pad_profile, values)
	if error == OK:
		controls.sync_pad_profile(pad_profile)
	return error

func capture_pad_binding(event: InputEvent, code: String) -> void:
	if event is InputEventKey:
		if event.keycode == KEY_ESCAPE and event.pressed and not event.echo:
			back_or_pause()
		return
	if capture_device >= 0 and event.device != capture_device:
		return
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START:
		back_or_pause()
		return
	if code.is_empty():
		return
	var mapping := controls.pad_bindings
	var other: Variant = mapping.profiles[pad_profile].find_key(code)
	var error := save_pad_bindings(mapping.reassigned(pad_profile, binding_action, code))
	if error != OK:
		binding_feedback = tr("BIND_SAVE_ERROR")
	elif other != null and other != binding_action:
		binding_feedback = tr("BIND_SWAPPED") % [binding_label(binding_action), binding_label(other)]
	else:
		binding_feedback = tr("BIND_SAVED") % [binding_label(binding_action), code]
	binding_action = ""
	refresh_binding_buttons()

func capture_binding(event: InputEventKey) -> void:
	if not event.pressed or event.echo:
		return
	captured_key = event.physical_keycode
	if event.keycode == KEY_ESCAPE:
		binding_action = ""
		binding_feedback = ""
	elif event.keycode == KEY_Y or not controls.keys.can_bind(event.physical_keycode):
		binding_feedback = tr("BIND_RESERVED")
	else:
		var other: Variant = controls.keys.bindings.find_key(event.physical_keycode)
		var error := controls.keys.save(title_settings, title_settings_path, controls.keys.reassign(binding_action, event.physical_keycode))
		if error != OK:
			binding_feedback = tr("BIND_SAVE_ERROR")
		elif other != null and other != binding_action:
			binding_feedback = tr("BIND_SWAPPED") % [tr(controls.keys.LABELS[binding_action]), tr(controls.keys.LABELS[other])]
		else:
			binding_feedback = tr("BIND_SAVED") % [tr(controls.keys.LABELS[binding_action]), controls.keys.label(binding_action)]
		binding_action = ""
	refresh_binding_buttons()

func close_help() -> void:
	editing_keys = false
	binding_action = ""
	clear_player_actions()
	match help_from:
		"settings":
			show_settings(SettingsItem.CONTROLS)
		"menu":
			show_menu(help_menu_focus)
		_:
			phase = help_from
			announcer.stream_paused = false
			clear_buttons()
			Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

func clear_buttons() -> void:
	pad_profile_button = null
	result_delay = 0
	menu_buttons.clear()
	overlay_buttons.clear()
	audio_focus.clear()
	volume_slider = null
	style_buttons.clear()
	for child in interface.get_children():
		interface.remove_child(child)
		child.queue_free()

func add_brush_button(label: String, at: Vector2, width: float) -> Button:
	var button := Button.new()
	button.text = label
	button.theme = TITLE_MENU_THEME
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.position = at
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	button.mouse_entered.connect(button.grab_focus)
	interface.add_child(button)
	button.size = Vector2(width, 28)
	return button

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
	if event is InputEventKey:
		if captured_key != KEY_NONE and event.physical_keycode == captured_key:
			if not event.pressed:
				captured_key = KEY_NONE
			get_viewport().set_input_as_handled()
			return
		if editing_keys and help_keyboard and not binding_action.is_empty():
			capture_binding(event)
			get_viewport().set_input_as_handled()
			return
	var pressed_code := controls.receive(event, pad_player(event.device))
	if phase not in PLAY_PHASES:
		controls.clear_actions()
	if editing_keys and not help_keyboard and not binding_action.is_empty():
		if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
			capture_pad_binding(event, pressed_code)
			get_viewport().set_input_as_handled()
			return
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
	if phase in ["fight", "survival"] and queue_turn(event):
		get_viewport().set_input_as_handled()
		return
	if phase == "bonus":
		# Preserve even a turn pressed and released between physics ticks.
		# Ball travel still advances only in the fixed physics update.
		bonus.aim_shield(controls.ball_practice_command(pads[0]))
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index not in MENU_BUTTONS:
			return
		if phase in PAD_MENUS:
			preferred_pad = event.device
		match event.button_index:
			JOY_BUTTON_START:
				back_or_pause()
			JOY_BUTTON_B:
				if phase not in PLAY_PHASES:
					back_or_pause()
			JOY_BUTTON_DPAD_UP:
				move_focus(-1)
			JOY_BUTTON_DPAD_DOWN:
				move_focus(1)
			JOY_BUTTON_DPAD_LEFT:
				move_horizontal(-1)
			JOY_BUTTON_DPAD_RIGHT:
				move_horizontal(1)
			JOY_BUTTON_A:
				activating_device = event.device
				activate_focus()
				activating_device = -1
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadMotion:
		if event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			var axes: Dictionary = menu_axis.get_or_add(event.device, {})
			var previous: int = axes.get(event.axis, 0)
			var direction := int(signf(event.axis_value)) if absf(event.axis_value) >= 0.7 else 0
			if absf(event.axis_value) < 0.35 or direction != 0:
				axes[event.axis] = direction
			if direction != 0 and direction != previous:
				if phase in PAD_MENUS:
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
		elif controls.keys.matches(event, "help") and (phase in PLAY_PHASES or (phase == "menu" and event.keycode not in MENU_NAVIGATION_KEYS)):
			show_help()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ENTER and phase not in PLAY_PHASES:
			activate_focus()
			get_viewport().set_input_as_handled()
		elif event.keycode in [KEY_LEFT, KEY_RIGHT] and phase not in PLAY_PHASES:
			move_horizontal(-1 if event.keycode == KEY_LEFT else 1)
			get_viewport().set_input_as_handled()

func queue_turn(event: InputEvent) -> bool:
	var slot := -1
	if event is InputEventKey and event.pressed and not event.echo and controls.keys.matches(event, "turn"):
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
		"audio_settings":
			show_settings()
		"credits":
			show_title(TitleItem.CREDITS)
		"fight", "courtyard", "bonus", "survival":
			show_pause()
		"pause":
			resume_play()
		"help":
			if editing_keys:
				if not binding_action.is_empty():
					binding_action = ""
					binding_feedback = ""
					refresh_binding_buttons()
				else:
					show_help_buttons(2)
			else:
				close_help()
		"round_end":
			show_training_menu() if solo_duel else show_menu()
		"bonus_end", "courtyard_end", "survival_end":
			show_training_menu()
		"training_menu":
			show_menu(MenuItem.TRAINING)
		"tournament_menu":
			show_menu()
		"language_menu":
			close_language_menu()
		"fighter_menu":
			show_tournament_setup()
		"player_profiles":
			profile_menu.close()

func move_focus(offset: int) -> void:
	var buttons: Array = menu_buttons if phase == "menu" else overlay_buttons
	if phase == "audio_settings":
		buttons = audio_focus
	if buttons.is_empty() or result_delay > 0:
		return
	var index := buttons.find(get_viewport().gui_get_focus_owner())
	buttons[posmod(index + offset, buttons.size())].grab_focus()

func move_horizontal(offset: int) -> void:
	var focused := get_viewport().gui_get_focus_owner()
	if phase == "player_profiles" and focused == profile_menu.selector:
		profile_menu.cycle(offset)
		return
	if pad_profile_button != null and focused == pad_profile_button:
		change_pad_profile(offset)
		return
	if volume_slider != null and focused == volume_slider:
		volume_slider.value += offset * 5
		return
	if phase == "audio_settings" and focused == overlay_buttons[AudioItem.ANNOUNCEMENTS]:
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

extends Node

const Profiles = preload("res://scripts/player_profiles.gd")
const MENU_FONT = preload("res://assets/settings_menu_font.tres")
var game
var slot := 0
var origin := "menu"
var selector: Button
var status: Label
var export_button: Button
var web_input: JavaScriptObject
var web_reader: JavaScriptObject
var web_callbacks: Array = []

func open(player_slot: int, from: String) -> void:
	slot = player_slot
	origin = from
	game.open_submenu("player_profiles")
	selector = profile_button("", 99, cycle.bind(1))
	selector.add_theme_font_override("font", game.MONO_FONT)
	selector.add_theme_font_size_override("font_size", 10)
	selector.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	profile_button(tr("PROFILE_CREATE"), 132, prompt_name)
	profile_button(tr("PROFILE_IMPORT"), 165, choose_file.bind(false))
	export_button = profile_button(tr("PROFILE_EXPORT"), 198, choose_file.bind(true))
	export_button.add_theme_color_override("font_disabled_color", Color("a39c97"))
	export_button.add_theme_stylebox_override("disabled", export_button.get_theme_stylebox("normal"))
	status = Label.new()
	status.position = Vector2(36, 235)
	status.size = Vector2(247, 56)
	status.add_theme_font_override("font", game.MONO_FONT)
	status.add_theme_font_size_override("font_size", 10)
	status.add_theme_color_override("font_color", Color("e2d4c6"))
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	game.interface.add_child(status)
	profile_button(tr("NAV_BACK"), 298, close)
	refresh()
	game.finish_submenu()

func profile_button(label: String, y: int, callback: Callable) -> Button:
	var button: Button = game.add_brush_button(label, Vector2(26, y), 263)
	button.add_theme_font_override("font", MENU_FONT)
	button.pressed.connect(callback)
	game.overlay_buttons.append(button)
	return button

func refresh() -> void:
	selector.text = "‹  %s  ›" % (tr("PROFILE_SEAT") % [slot + 1, game.profile_name(slot)])
	export_button.disabled = game.profile_ids[slot] == ""
	export_button.focus_mode = Control.FOCUS_NONE if export_button.disabled else Control.FOCUS_ALL
	if export_button.disabled:
		game.overlay_buttons.erase(export_button)
	elif export_button not in game.overlay_buttons:
		game.overlay_buttons.insert(game.overlay_buttons.size() - 1, export_button)
	game.set_neighbors(game.overlay_buttons)
	if OS.has_feature("web") and not OS.is_userfs_persistent():
		show_status("PROFILE_VOLATILE")
	else:
		show_status("PROFILE_GUEST_HINT" if export_button.disabled else "PROFILE_LOCAL_HINT")

func cycle(direction: int) -> void:
	var choices: Array = [""]
	var ids: Array = game.profiles.players.keys()
	ids.sort_custom(func(a, b): return str(game.profiles.players[a].name).naturalnocasecmp_to(game.profiles.players[b].name) < 0)
	var setup: Vector2i = game.setup_options[game.setup_index] if origin == "fighter_menu" else Vector2i(1, 0)
	for id in ids:
		var owner: int = game.profile_ids.find(id)
		if owner == -1 or owner == slot or owner >= setup.x + setup.y:
			choices.append(id)
	var current: int = choices.find(game.profile_ids[slot])
	choose(choices[posmod(current + direction, choices.size())])

func choose(id: String) -> bool:
	if not game.select_player_profile(slot, id):
		show_status("PROFILE_WRITE_ERROR")
		return false
	refresh()
	return true

func show_status(key: String) -> void:
	status.text = tr(key)

func prompt_name() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = tr("PROFILE_CREATE")
	dialog.ok_button_text = tr("PROFILE_CREATE")
	dialog.cancel_button_text = tr("NAV_BACK")
	var field := LineEdit.new()
	field.placeholder_text = tr("PROFILE_NAME_PROMPT")
	field.accessibility_name = field.placeholder_text
	field.max_length = Profiles.MAX_NAME
	field.custom_minimum_size.x = 275
	dialog.add_child(field)
	game.interface.add_child(dialog)
	dialog.register_text_enter(field)
	dialog.confirmed.connect(func(): create_named(field.text))
	dialog.visibility_changed.connect(func():
		if not dialog.visible:
			dialog.queue_free())
	dialog.popup_centered()
	field.grab_focus()

func create_named(display_name: String) -> void:
	var id: String = game.profiles.create_profile(display_name)
	if id.is_empty():
		show_status(game.profiles.error_key)
	elif choose(id):
		show_status("PROFILE_CREATED")

func close() -> void:
	release_web_picker()
	if origin == "fighter_menu":
		game.show_fighter_selection()
		game.overlay_buttons[slot * 2 + 1].grab_focus()
	else:
		game.show_menu(game.MenuItem.PROFILES)

func filename() -> String:
	return "Kumite-%s.json" % game.profile_name(slot).validate_filename()

func choose_file(exporting: bool) -> void:
	var contents := ""
	if exporting:
		contents = game.profiles.export_profile(game.profile_ids[slot])
		if contents.is_empty():
			show_status("PROFILE_READ_ERROR")
			return
	if OS.has_feature("web"):
		if exporting:
			JavaScriptBridge.download_buffer(contents.to_utf8_buffer(), filename(), "application/json")
			show_status("PROFILE_DOWNLOAD")
		else:
			open_web_picker()
		return
	var dialog := FileDialog.new()
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE if exporting else FileDialog.FILE_MODE_OPEN_FILE
	dialog.title = tr("PROFILE_EXPORT" if exporting else "PROFILE_IMPORT")
	dialog.add_filter("*.json", tr("PROFILE_FILE"))
	dialog.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	if exporting:
		dialog.current_file = filename()
		dialog.file_selected.connect(func(path: String):
			show_status("PROFILE_EXPORTED" if Profiles.write_json(path, contents) else "PROFILE_WRITE_ERROR"))
	else:
		dialog.file_selected.connect(func(path: String): receive_backup(Profiles.read_backup(path)))
	game.interface.add_child(dialog)
	dialog.visibility_changed.connect(func():
		if not dialog.visible:
			dialog.queue_free())
	dialog.popup_centered_clamped(Vector2i(575, 310), 0.9)

func receive_backup(contents: String) -> void:
	var id: String = game.profiles.import_profile(contents)
	if id.is_empty():
		show_status(game.profiles.error_key)
		return
	var owner: int = game.profile_ids.find(id)
	if origin == "fighter_menu" and owner >= 0 and owner != slot:
		var setup: Vector2i = game.setup_options[game.setup_index]
		if owner < setup.x + setup.y:
			game.bind_training_profile()
			show_status("PROFILE_IMPORTED_OTHER")
			return
	if choose(id):
		show_status("PROFILE_IMPORTED")

func open_web_picker() -> void:
	release_web_picker()
	var document := JavaScriptBridge.get_interface("document")
	web_input = document.createElement("input")
	web_input.type = "file"
	web_input.accept = ".json,application/json"
	web_input.style.display = "none"
	document.body.appendChild(web_input)
	web_callbacks = [JavaScriptBridge.create_callback(web_file_selected),
		JavaScriptBridge.create_callback(web_file_loaded), JavaScriptBridge.create_callback(web_file_failed),
		JavaScriptBridge.create_callback(func(_args): release_web_picker())]
	web_input.onchange = web_callbacks[0]
	web_input.oncancel = web_callbacks[3]
	web_input.click()

func web_file_selected(_args: Array) -> void:
	if web_input.files.length == 0:
		release_web_picker()
		return
	var file: JavaScriptObject = web_input.files[0]
	if file.size > Profiles.MAX_BYTES:
		web_file_failed([])
		return
	web_reader = JavaScriptBridge.create_object("FileReader")
	web_reader.onload = web_callbacks[1]
	web_reader.onerror = web_callbacks[2]
	web_reader.readAsText(file)

func web_file_loaded(_args: Array) -> void:
	var contents: String = web_reader.result
	release_web_picker()
	receive_backup(contents)

func web_file_failed(_args: Array) -> void:
	release_web_picker()
	show_status("PROFILE_INVALID")

func release_web_picker() -> void:
	if web_input:
		web_input.onchange = null
		web_input.oncancel = null
		web_input.remove()
		web_input = null
	if web_reader:
		web_reader.onload = null
		web_reader.onerror = null
		web_reader = null
	web_callbacks.clear()

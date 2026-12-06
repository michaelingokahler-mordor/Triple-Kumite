extends RefCounted

const DEFAULTS := {
	"up": KEY_W, "down": KEY_S, "left": KEY_A, "right": KEY_D,
	"modifier": KEY_F, "turn": KEY_E, "help": KEY_H,
}
const LABELS := {
	"up": "HELP_UP", "down": "HELP_DOWN", "left": "BIND_LEFT", "right": "BIND_RIGHT",
	"modifier": "BIND_MODIFIER", "turn": "INPUT_TURN", "help": "BIND_HELP",
}

var bindings := DEFAULTS.duplicate()

func load_settings(settings: ConfigFile) -> void:
	bindings = DEFAULTS.duplicate()
	var saved: Variant = settings.get_value("keyboard", "bindings", {})
	if not saved is Dictionary or saved.is_empty():
		return
	var loaded := DEFAULTS.duplicate()
	for action in DEFAULTS:
		var code: Variant = saved.get(action, DEFAULTS[action])
		if not code is int or not can_bind(code):
			return
		loaded[action] = code
	for code in loaded.values():
		if loaded.values().count(code) != 1:
			return
	bindings = loaded

func save(settings: ConfigFile, path: String, updated: Dictionary) -> Error:
	var previous: Variant = settings.get_value("keyboard", "bindings", {})
	var had_bindings := settings.has_section_key("keyboard", "bindings")
	settings.set_value("keyboard", "bindings", updated)
	var error := settings.save(path)
	if error == OK:
		bindings = updated
	elif had_bindings:
		settings.set_value("keyboard", "bindings", previous)
	else:
		settings.erase_section_key("keyboard", "bindings")
	return error

func reassign(action: String, code: Key) -> Dictionary:
	var updated := bindings.duplicate()
	var other: Variant = bindings.find_key(code)
	if other != null:
		updated[other] = bindings[action]
	updated[action] = code
	return updated

static func key_label_code(code: Key) -> Key:
	if DisplayServer.get_name() == "headless":
		return code
	var label := DisplayServer.keyboard_get_label_from_physical(code)
	return code if label == KEY_NONE else label

static func can_bind(code: Key) -> bool:
	return (code > KEY_NONE and code < KEY_UNKNOWN and code not in [KEY_ESCAPE, KEY_F11, KEY_META]
		and key_label_code(code) != KEY_Y and OS.get_keycode_string(code) != "")

func pressed(action: String) -> bool:
	return Input.is_physical_key_pressed(bindings[action])

func matches(event: InputEventKey, action: String) -> bool:
	return event.physical_keycode == bindings[action]

func label(action: String) -> String:
	var code := key_label_code(bindings[action])
	match code:
		KEY_UP: return "↑"
		KEY_DOWN: return "↓"
		KEY_LEFT: return "←"
		KEY_RIGHT: return "→"
		KEY_SPACE: return tr("BIND_SPACE")
	return OS.get_keycode_string(code)

func chord(direction: Vector2i, modifier := false) -> String:
	var keys := PackedStringArray()
	if direction.y != 0:
		keys.append(label("up" if direction.y < 0 else "down"))
	if direction.x != 0:
		keys.append(label("left" if direction.x < 0 else "right"))
	if modifier:
		keys.append(label("modifier"))
	return "—" if keys.is_empty() else " + ".join(keys)

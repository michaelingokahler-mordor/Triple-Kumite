extends RefCounted

const DEFAULTS := {
	"punch": "A", "punch_alt": "RB", "kick": "B", "kick_alt": "RT",
	"jump": "X", "jump_alt": "LT", "turn": "LB", "special": "Y",
}
const ACTIONS := {
	"punch": "INPUT_PUNCH", "kick": "INPUT_KICK", "jump": "PAD_JUMP_ROLL",
	"turn": "INPUT_TURN", "special": "PAD_SPECIAL",
}
const BUTTONS := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
}
const TRIGGERS := {JOY_AXIS_TRIGGER_LEFT: "LT", JOY_AXIS_TRIGGER_RIGHT: "RT"}

var profiles: Array[Dictionary] = [DEFAULTS.duplicate(), DEFAULTS.duplicate(), DEFAULTS.duplicate()]

func load_settings(settings: ConfigFile) -> void:
	for player in profiles.size():
		profiles[player] = DEFAULTS.duplicate()
		var saved: Variant = settings.get_value("gamepads", str(player + 1), {})
		if not saved is Dictionary or saved.is_empty():
			continue
		var values := {}
		for slot in DEFAULTS:
			var code: Variant = saved.get(slot, DEFAULTS[slot])
			if (code not in BUTTONS.values() and code not in TRIGGERS.values()) or code in values.values():
				break
			values[slot] = code
		if values.size() == DEFAULTS.size():
			profiles[player] = values

func reassigned(player: int, slot: String, code: String) -> Dictionary:
	var updated := profiles[player].duplicate()
	var other: Variant = updated.find_key(code)
	if other != null:
		updated[other] = updated[slot]
	updated[slot] = code
	return updated

func save(settings: ConfigFile, path: String, player: int, values: Dictionary) -> Error:
	var key := str(player + 1)
	var previous: Variant = settings.get_value("gamepads", key, null) if settings.has_section_key("gamepads", key) else null
	settings.set_value("gamepads", key, values)
	var error := settings.save(path)
	if error == OK:
		profiles[player] = values
	elif previous == null:
		settings.erase_section_key("gamepads", key)
	else:
		settings.set_value("gamepads", key, previous)
	return error

func label(player: int, action: String) -> String:
	var bindings := profiles[player]
	if bindings.has(action + "_alt"):
		return "%s/%s" % [bindings[action], bindings[action + "_alt"]]
	return bindings[action]

func action_label(slot: String) -> String:
	var label := tr(ACTIONS[slot.trim_suffix("_alt")])
	return tr("PAD_ALT_ACTION") % label if slot.ends_with("_alt") else label

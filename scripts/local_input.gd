extends RefCounted

const Fighter = preload("res://scripts/fighter.gd")
const KEYBOARD := -1
const CPU := -2
const STICK_ENTER := 0.28
const STICK_RELEASE := 0.21
const DIAGONAL_ENTER := 0.38
const DIAGONAL_RELEASE := 0.28
const TRIGGER_ENTER := 0.55
const TRIGGER_RELEASE := 0.35

var pads: Dictionary = {}
var keys := preload("res://scripts/keyboard_bindings.gd").new()
var pad_bindings := preload("res://scripts/gamepad_bindings.gd").new()
const PAD_ACTIONS := {
	"punch": Fighter.PAD_PUNCH, "kick": Fighter.PAD_KICK, "jump": Fighter.PAD_JUMP,
	"turn": Fighter.PAD_TURN, "special": Fighter.PAD_SPECIAL,
}

func receive(event: InputEvent, player := 0) -> String:
	if event is not InputEventJoypadButton and event is not InputEventJoypadMotion:
		return ""
	var pad: Dictionary = pads.get_or_add(event.device, {"buttons": {}, "axes": {}, "inputs": {}})
	var code := ""
	var pressed := false
	if event is InputEventJoypadButton:
		pad.buttons[event.button_index] = event.pressed
		code = pad_bindings.BUTTONS.get(event.button_index, "")
		pressed = event.pressed
	else:
		pad.axes[event.axis] = event.axis_value
		code = pad_bindings.TRIGGERS.get(event.axis, "")
		pressed = event.axis_value > TRIGGER_RELEASE if pad.inputs.get(code, false) else event.axis_value >= TRIGGER_ENTER
	var rising: bool = pressed and not code.is_empty() and not pad.inputs.get(code, false)
	if not code.is_empty():
		pad.inputs[code] = pressed
	pad.player = player
	update_actions(event.device, pad)
	return code if rising else ""

func forget(device: int) -> void:
	pads.erase(device)

func clear_actions(device: int = CPU) -> void:
	if device != CPU:
		if pads.has(device):
			pads[device].erase("pending")
		return
	for pad in pads.values():
		pad.erase("pending")

func update_actions(device: int, pad: Dictionary) -> void:
	var bindings := pad_bindings.profiles[int(pad.player)]
	var previous: Dictionary = pad.get_or_add("held_actions", {})
	for action in PAD_ACTIONS:
		var group: int = PAD_ACTIONS[action]
		var held: bool = pad.inputs.get(bindings[action], false) or pad.inputs.get(bindings.get(action + "_alt", ""), false)
		if held and not previous.get(group, false):
			var direction := pad_command(device)
			if group in [Fighter.PAD_TURN, Fighter.PAD_SPECIAL] or direction.x != 0 or direction.y != 0:
				pad.pending = Vector3i(direction.x, direction.y, group)
		previous[group] = held

func sync_pad_profile(player: int) -> void:
	for device in pads:
		var pad: Dictionary = pads[device]
		if pad.player == player:
			update_actions(device, pad)
			pad.erase("pending")

func pad_command(device: int) -> Vector3i:
	if not pads.has(device):
		return Vector3i.ZERO
	var pad: Dictionary = pads[device]
	var buttons: Dictionary = pad.buttons
	var axes: Dictionary = pad.axes
	var horizontal := int(buttons.get(JOY_BUTTON_DPAD_RIGHT, false)) - int(buttons.get(JOY_BUTTON_DPAD_LEFT, false))
	var vertical := int(buttons.get(JOY_BUTTON_DPAD_DOWN, false)) - int(buttons.get(JOY_BUTTON_DPAD_UP, false))
	var stick := Vector2(axes.get(JOY_AXIS_LEFT_X, 0.0), axes.get(JOY_AXIS_LEFT_Y, 0.0))
	var recognized_stick := stick_direction(stick, pad.get("stick_direction", Vector2i.ZERO))
	pad.stick_direction = recognized_stick
	var dpad := Vector2i(horizontal, vertical)
	var direction := recognized_stick if dpad == Vector2i.ZERO else dpad
	var punch: String = pad_bindings.profiles[int(pad.player)].punch
	return Vector3i(direction.x, direction.y, int(pad.inputs.get(punch, false)))

func combat_command(device: int, allow_keyboard: bool = false) -> Vector3i:
	if device == KEYBOARD or allow_keyboard:
		var keyboard := keyboard_command()
		if keyboard != Vector3i.ZERO or device == KEYBOARD:
			clear_actions(device)
			return keyboard
	if device < 0:
		return Vector3i(0, 0, Fighter.PAD_MOVE)
	if pads.has(device) and pads[device].has("pending"):
		var pending: Vector3i = pads[device].pending
		pads[device].erase("pending")
		return pending
	var command := pad_command(device)
	return Vector3i(command.x, command.y, Fighter.PAD_MOVE)

func keyboard_command() -> Vector3i:
	var x := int(keys.pressed("right")) - int(keys.pressed("left"))
	var y := int(keys.pressed("down")) - int(keys.pressed("up"))
	var action := keys.pressed("modifier")
	return Vector3i(x, y, int(action))

func ball_practice_command(device: int) -> Vector3i:
	var left := shield_key_pressed("left", KEY_LEFT)
	var right := shield_key_pressed("right", KEY_RIGHT)
	var up := shield_key_pressed("up", KEY_UP)
	var down := shield_key_pressed("down", KEY_DOWN)
	if left or right or up or down:
		return Vector3i(int(right) - int(left), int(down) - int(up), 0)
	return pad_command(device)

func shield_key_pressed(action: String, arrow: Key) -> bool:
	return keys.pressed(action) or (Input.is_physical_key_pressed(arrow) and not keys.bindings.values().has(arrow))

static func stick_direction(stick: Vector2, previous: Vector2i) -> Vector2i:
	var threshold := STICK_ENTER if previous == Vector2i.ZERO else STICK_RELEASE
	if stick.length_squared() < threshold * threshold:
		return Vector2i.ZERO
	var horizontal := absf(stick.x)
	var vertical := absf(stick.y)
	var direction := Vector2i(int(signf(stick.x)), int(signf(stick.y)))
	var diagonal_threshold := DIAGONAL_RELEASE if previous == direction else DIAGONAL_ENTER
	if minf(horizontal, vertical) >= maxf(horizontal, vertical) * diagonal_threshold:
		return direction
	return Vector2i(direction.x, 0) if horizontal > vertical else Vector2i(0, direction.y)
